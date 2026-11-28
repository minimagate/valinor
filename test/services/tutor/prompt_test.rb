require "test_helper"

class TutorPromptTest < ActiveSupport::TestCase
  setup do
    @course = create_course
    @conversation = @course.conversations.create!
  end

  def say(role, content, status: "complete") = @conversation.messages.create!(role: role, content: content, status: status)

  test "system prompt names the course and its structure, and the history follows" do
    say("user", "Hello")
    say("assistant", "Hi, what are we studying?")
    current = say("user", "Subgroups")
    messages = Tutor::Prompt.new(@conversation, up_to: current).messages
    assert_equal "system", messages.first[:role]
    assert_includes messages.first[:content], "Aritmetica"
    assert_equal %w[user assistant], messages.drop(1).map { |m| m[:role] }
  end

  test "tool calls are replayed before the answer they led to" do
    say("user", "gcd?")
    answer = say("assistant", "It is 6.")
    answer.tool_executions.create!(call_id: "call_1", name: "calculate", arguments: '{"operation":"gcd","values":[12,18]}', result: '{"result":"6"}')
    answer.tool_executions.create!(call_id: "call_2", name: "get_block", arguments: '{"block":"blk_x"}', error: "No block blk_x in this course", result: nil)
    turn = Tutor::Prompt.new(@conversation).messages.drop(2)
    assert_equal %w[assistant tool tool assistant], turn.map { |m| m[:role] }
    assert_equal %w[call_1 call_2], turn.first[:tool_calls].map { |c| c[:id] }
    assert_equal "Error: No block blk_x in this course", turn[2][:content]
    assert_equal "It is 6.", turn.last[:content]
  end

  test "failed and still-streaming messages are not replayed" do
    say("user", "One")
    say("assistant", "broken", status: "failed")
    say("assistant", "partial", status: "streaming")
    assert_equal [ "One" ], Tutor::Prompt.new(@conversation).messages.drop(1).map { |m| m[:content] }
  end

  test "a block conversation puts the block in the prompt, memory stays out when blank" do
    block = @course.blocks.first
    conversation = @course.conversations.create!(block: block)
    system = Tutor::Prompt.new(conversation).messages.first[:content]
    assert_includes system, block.uid
    assert_not_includes system, "What you remember about this student"
  end

  test "pinned memory appears in the system prompt" do
    memory = Memory.for(@course)
    memory.append_version!(Memory::Schema.empty(:course).merge("general_state" => "Likes proofs by contradiction."), source: "manual")
    @conversation.update!(course_memory_version: memory.current_version, global_memory_version: Memory.global.current_version)
    assert_includes Tutor::Prompt.new(@conversation).messages.first[:content], "Likes proofs by contradiction."
  end
end
