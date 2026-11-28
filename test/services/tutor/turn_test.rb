require "test_helper"

class TutorTurnTest < ActiveSupport::TestCase
  KEY = "sk-or-test-SECRET-123".freeze
  URL = "https://openrouter.ai/api/v1/chat/completions".freeze

  setup do
    @course = create_course
    @other = create_course(title: "Topology", concepts: { "Spaces" => [ "Open sets" ] })
    @conversation = @course.conversations.create!
    @user, @assistant = Message.send_to_tutor!(@conversation, "What is the gcd of 12 and 18?")
    # The job is enqueued by send_to_tutor!, but tests drive the turn directly.
  end

  def chunk(delta = {}, finish: nil)
    "data: #{{ "choices" => [ { "delta" => delta, "finish_reason" => finish } ] }.to_json}\n\n"
  end

  def sse(*events) = events.join + "data: [DONE]\n\n"

  def tool_call_response(id, name, arguments)
    sse(chunk({ "tool_calls" => [ { "index" => 0, "id" => id, "function" => { "name" => name, "arguments" => arguments } } ] }), chunk({}, finish: "tool_calls"))
  end

  def text_response(*pieces) = sse(*pieces.map { |t| chunk({ "content" => t }) }, chunk({}, finish: "stop"))

  def run_turn(*bodies)
    stub_request(:post, URL).to_return(*bodies.map { |body| { status: 200, body: body } })
    client = Llm::OpenRouter::Client.new(api_key: KEY)
    stream = Tutor::Stream.new(@assistant)
    status = Tutor::Turn.new(@assistant, stream: stream, client: client, model: "test/model").call
    stream.finish(status.to_s)
    status
  end

  test "streams a plain answer into the message" do
    assert_equal :complete, run_turn(text_response("The gcd ", "is 6."))
    @assistant.reload
    assert_equal "complete", @assistant.status
    assert_equal "The gcd is 6.", @assistant.content
  end

  test "runs the calculator, records the call and answers with its result" do
    status = run_turn(tool_call_response("call_1", "calculate", { operation: "gcd", values: [ 12, 18 ] }.to_json), text_response("It is 6."))
    assert_equal :complete, status
    execution = @assistant.reload.tool_executions.sole
    assert_equal "calculate", execution.name
    assert_includes execution.result, "6"
    assert_nil execution.error
    assert_equal "It is 6.", @assistant.content
    assert_requested(:post, URL, times: 2)
  end

  test "sends the tool result back to the model in the second request" do
    run_turn(tool_call_response("call_1", "calculate", { operation: "gcd", values: [ 12, 18 ] }.to_json), text_response("6"))
    second = nil
    assert_requested(:post, URL, times: 2) { |req| second = JSON.parse(req.body) }
    roles = second["messages"].map { |m| m["role"] }
    assert_equal %w[system user assistant tool], roles
    assert_equal "call_1", second["messages"].last["tool_call_id"]
    assert_equal %w[calculate get_course_structure list_blocks get_block], second["tools"].map { |t| t["function"]["name"] }
  end

  test "a block from another course is refused and the model is told so" do
    foreign = @other.blocks.first.uid
    run_turn(tool_call_response("call_1", "get_block", { block: foreign }.to_json), text_response("I could not find it."))
    execution = @assistant.reload.tool_executions.sole
    assert_match(/No block .* in this course/, execution.error)
    assert_not_includes execution.result.to_s, "Statement of Open sets"
  end

  test "an unknown tool is an error result, not a crash" do
    run_turn(tool_call_response("call_1", "delete_everything", "{}"), text_response("Sorry."))
    assert_predicate @assistant.reload.tool_executions.sole.error, :present?
    assert_equal "complete", @assistant.status
  end

  test "a model that keeps calling tools is stopped after the step limit" do
    bodies = Array.new(Tutor::Turn::MAX_STEPS - 1) { tool_call_response("c", "list_blocks", "{}") } + [ text_response("Final.") ]
    assert_equal :complete, run_turn(*bodies)
    assert_equal "Final.", @assistant.reload.content
    last = nil
    assert_requested(:post, URL, times: Tutor::Turn::MAX_STEPS) { |req| last = JSON.parse(req.body) }
    assert_nil last["tools"], "the final step offers no tools"
  end

  test "a request made while stopped ends the turn without overwriting the stop" do
    @assistant.update!(status: "stopped")
    stub_request(:post, URL).to_return(status: 200, body: text_response("late text"))
    stream = Tutor::Stream.new(@assistant)
    status = Tutor::Turn.new(@assistant, stream: stream, client: Llm::OpenRouter::Client.new(api_key: KEY), model: "m").call
    stream.finish(status.to_s)
    assert_equal :stopped, status
    assert_equal "stopped", @assistant.reload.status
  end

  test "finish never overwrites a stop with complete" do
    stream = Tutor::Stream.new(@assistant)
    stream.append("partial")
    Message.where(id: @assistant.id).update_all(status: "stopped")
    stream.finish("complete")
    assert_equal "stopped", @assistant.reload.status
  end

  test "the api key never reaches the database or the message" do
    run_turn(tool_call_response("call_1", "calculate", { operation: "gcd", values: [ 12, 18 ] }.to_json), text_response("6"))
    haystack = [ Message.pluck(:content, :error), ToolExecution.pluck(:arguments, :result, :error) ].flatten.join
    assert_not_includes haystack, KEY
  end
end
