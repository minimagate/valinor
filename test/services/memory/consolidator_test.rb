require "test_helper"

class MemoryConsolidatorTest < ActiveSupport::TestCase
  # Stands in for the model: returns queued answers and records what it was asked.
  class FakeClient
    attr_reader :calls

    def initialize(*answers) = (@answers = answers; @calls = [])

    def json(model:, messages:, schema:, name:, max_tokens:)
      @calls << { model: model, messages: messages, schema: schema }
      @answers.shift || raise("unexpected extra call")
    end
  end

  setup do
    @course = create_course
    @block = @course.blocks.first
    @conversation = @course.conversations.create!
    @conversation.messages.create!(role: "user", content: "I don't see why subgroups must contain the identity.")
    @conversation.messages.create!(role: "assistant", content: "Because a subgroup is a group.", status: "complete")
  end

  def course_answer(overrides = {})
    Memory::Schema.empty(:course).except("schema_version").merge(
      "general_state" => "Working through subgroups.",
      "developing_understanding" => [ { "text" => "Identity in subgroups", "evidence" => [ @block.uid, @conversation.uid, "blk_invented" ] } ],
      "recent_sessions" => [ { "date" => "2026-11-28", "summary" => "Asked about the identity.", "unresolved" => "", "conversation" => @conversation.uid } ]
    ).merge(overrides)
  end

  def global_answer = Memory::Schema.empty(:global).except("schema_version").merge("explanation_styles" => [ "Short worked examples." ])

  def consolidate(*answers)
    client = FakeClient.new(*answers)
    count = Memory::Consolidator.new(@course, client: client, model: "test/memory").call
    [ count, client ]
  end

  test "appends a course and a global version and advances the cursor" do
    count, client = consolidate(course_answer, global_answer)
    assert_equal 1, count
    assert_equal 2, client.calls.size
    assert_equal "test/memory", client.calls.first[:model]
    assert_equal 1, Memory.for(@course).current_number
    assert_equal 1, Memory.global.current_number
    assert_equal "consolidation", Memory.for(@course).current_version.source
    assert_equal @conversation.messages.maximum(:id), @conversation.reload.consolidated_through_message_id
  end

  test "a conversation whose answer is still streaming is left for later, then included whole" do
    streaming = @conversation.messages.create!(role: "assistant", content: "", status: "streaming")
    count, client = consolidate
    assert_equal 0, count
    assert_empty client.calls
    assert_equal 0, @conversation.reload.consolidated_through_message_id.to_i

    streaming.update!(content: "Because it is closed under inverses.", status: "complete")
    _count, client = consolidate(course_answer, global_answer)
    sent = client.calls.first[:messages].last[:content]
    assert_includes sent, "Because it is closed under inverses."
    assert_equal streaming.id, @conversation.reload.consolidated_through_message_id
  end

  test "a transcript cut by the budget ends on a tutor reply" do
    chars = Memory::Consolidator::MESSAGE_CHARS
    long = "y" * chars
    @conversation.messages.destroy_all
    @conversation.messages.create!(role: "user", content: "Question one")
    answer = @conversation.messages.create!(role: "assistant", content: "Answer one", status: "complete")
    (Memory::Consolidator::TRANSCRIPT_BUDGET / chars + 2).times do
      @conversation.messages.create!(role: "user", content: long)
      @conversation.messages.create!(role: "assistant", content: long, status: "complete")
    end
    consolidate(course_answer, global_answer)
    through = @conversation.reload.consolidated_through_message_id
    assert_operator through, :>=, answer.id
    assert @conversation.messages.find(through).assistant?
    assert_operator @conversation.unconsolidated_messages.count, :>, 0
  end

  test "drops evidence ids that do not exist in the course" do
    consolidate(course_answer, global_answer)
    evidence = Memory.for(@course).content["developing_understanding"].first["evidence"]
    assert_equal [ @block.uid, @conversation.uid ], evidence
  end

  test "does nothing, and calls nothing, when there is nothing new" do
    consolidate(course_answer, global_answer)
    count, client = consolidate
    assert_equal 0, count
    assert_empty client.calls
    assert_equal 1, Memory.for(@course).current_number
  end

  test "an unchanged memory does not create a new version" do
    consolidate(course_answer, global_answer)
    @conversation.messages.create!(role: "user", content: "Thanks.")
    same_course = Memory.for(@course).content.except("schema_version")
    same_global = Memory.global.content.except("schema_version")
    consolidate(same_course, same_global)
    assert_equal 1, Memory.for(@course).current_number
    assert_equal 1, Memory.global.current_number
  end

  test "an invalid answer is corrected once, then accepted" do
    bad = course_answer("general_state" => "x" * 5000)
    _count, client = consolidate(bad, course_answer, global_answer)
    assert_equal 3, client.calls.size
    assert_match(/rejected/, client.calls[1][:messages].last[:content])
    assert_equal "Working through subgroups.", Memory.for(@course).content["general_state"]
  end

  test "two invalid answers in a row fail without writing anything" do
    bad = course_answer("general_state" => "x" * 5000)
    assert_raises(Valinor::Error::Invalid) { consolidate(bad, bad) }
    assert_equal 0, Memory.for(@course).current_number
    assert_equal 0, @conversation.reload.consolidated_through_message_id.to_i
  end

  test "a memory edited meanwhile wins over a slow consolidation" do
    client = FakeClient.new(course_answer, global_answer)
    consolidator = Memory::Consolidator.new(@course, client: client)
    original = client.method(:json)
    course = @course
    client.define_singleton_method(:json) do |**args|
      Memory.for(course).append_version!(Memory::Schema.empty(:course).merge("general_state" => "Edited by hand."), source: "manual") if Memory.for(course).current_number.zero?
      original.call(**args)
    end
    assert_equal 0, consolidator.call
    assert_equal "Edited by hand.", Memory.for(@course).content["general_state"]
    assert_equal 1, Memory.for(@course).current_number
  end

  test "sends transcripts but never anything resembling a credential" do
    _count, client = consolidate(course_answer, global_answer)
    sent = client.calls.to_json
    assert_includes sent, "subgroups must contain the identity"
    assert_no_match(/sk-or-/, sent)
  end

  test "context renders pinned memory and stays empty for blank memory" do
    assert_nil Memory::Context.for(@conversation)
    Memory.for(@course).append_version!(Memory::Schema.normalize(course_answer, :course), source: "manual")
    @conversation.update!(course_memory_version: Memory.for(@course).current_version, global_memory_version: Memory.global.current_version)
    text = Memory::Context.for(@conversation)
    assert_includes text, "Working through subgroups."
    assert_includes text, "Identity in subgroups"
  end
end
