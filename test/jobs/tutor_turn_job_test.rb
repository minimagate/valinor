require "test_helper"

class TutorTurnJobTest < ActiveJob::TestCase
  KEY = "sk-or-test-SECRET-123".freeze
  URL = "https://openrouter.ai/api/v1/chat/completions".freeze

  setup do
    @original_key = ENV["OPENROUTER_API_KEY"]
    ENV["OPENROUTER_API_KEY"] = KEY
    @course = create_course
    @conversation = @course.conversations.create!
    _user, @assistant = Message.send_to_tutor!(@conversation, "Hello")
    clear_enqueued_jobs
  end

  teardown { ENV["OPENROUTER_API_KEY"] = @original_key }

  # The consolidator would call the (stubbed) provider; these tests are about the turn.
  def without_consolidation
    original = Memory::Consolidator.method(:new)
    Memory::Consolidator.define_singleton_method(:new) { |*| Struct.new(:call).new(0) }
    yield
  ensure
    Memory::Consolidator.define_singleton_method(:new, original)
  end

  def sse(text) = "data: #{{ "choices" => [ { "delta" => { "content" => text }, "finish_reason" => nil } ] }.to_json}\n\ndata: [DONE]\n\n"

  test "send_to_tutor! creates both messages and enqueues the job" do
    conversation = @course.conversations.create!
    assert_enqueued_jobs 1, only: TutorTurnJob do
      user, assistant = Message.send_to_tutor!(conversation, "Hi")
      assert_equal %w[user assistant], [ user.role, assistant.role ]
      assert_equal "streaming", assistant.status
    end
  end

  test "completes the message and schedules consolidation" do
    stub_request(:post, URL).to_return(status: 200, body: sse("Hi there."))
    perform_enqueued_jobs(only: TutorTurnJob) { TutorTurnJob.perform_now(@assistant.id) }
    assert_equal "complete", @assistant.reload.status
    assert_equal "Hi there.", @assistant.content
    assert_enqueued_with(job: ConsolidateMemoryJob, args: [ @course.id ])
  end

  test "an authentication failure fails the message with a clear error and no key" do
    stub_request(:post, URL).to_return(status: 401, body: { error: { message: "No auth credentials found" } }.to_json)
    TutorTurnJob.perform_now(@assistant.id)
    @assistant.reload
    assert_equal "failed", @assistant.status
    assert_predicate @assistant.error, :present?
    assert_not_includes [ @assistant.error, @assistant.content ].join, KEY
    assert_no_enqueued_jobs only: ConsolidateMemoryJob
  end

  test "a message that is no longer streaming is left alone" do
    @assistant.update!(status: "stopped")
    TutorTurnJob.perform_now(@assistant.id)
    assert_not_requested :post, URL
    assert_equal "stopped", @assistant.reload.status
  end

  test "a new conversation pins the memory it starts with, and later changes do not move it" do
    course_memory = Memory.for(@course)
    content = Memory::Schema.empty(:course).merge("general_state" => "Comfortable with subgroups.")
    course_memory.append_version!(content, source: "manual")
    stub_request(:post, URL).to_return(status: 200, body: sse("Ok."))
    without_consolidation { TutorTurnJob.perform_now(@assistant.id) }
    @conversation.reload
    assert_predicate @conversation.memory_pinned_at, :present?
    assert_equal 1, @conversation.course_memory_version.number

    course_memory.append_version!(content.merge("general_state" => "Changed later."), source: "manual")
    assert_equal 1, @conversation.reload.course_memory_version.number
    assert_includes Memory::Context.for(@conversation), "Comfortable with subgroups."
  end
end
