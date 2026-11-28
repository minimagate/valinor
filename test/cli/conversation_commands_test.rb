require "test_helper"

class ConversationCommandsTest < ActiveSupport::TestCase
  setup do
    @course = create_course
    @block = @course.blocks.first
    @conversation = Conversation.create!(course: @course, block: @block, title: "Subgroup test")
    @conversation.messages.create!(role: "user", content: "Why is a subgroup closed?", status: "complete")
    @answer = @conversation.messages.create!(role: "assistant", content: "Because of the group axioms.", status: "complete")
    @answer.tool_executions.create!(call_id: "call_1", name: "lookup", arguments: "{\"term\":\"closure\"}", result: "found")
  end

  test "list shows the course's conversations newest first" do
    older = Conversation.create!(course: @course, title: "Older")
    older.update_column(:updated_at, 1.day.ago)
    @conversation.update_column(:updated_at, 1.hour.ago)

    ids = cli_json("conversation", "list", @course.slug)["data"].pluck("id")
    assert_equal [ @conversation.uid, older.uid ], ids
  end

  test "show prints the title, block and each message as role: content" do
    assert_equal 2, cli_json("conversation", "show", @conversation.uid)["data"]["messages"]
    assert_equal "Subgroup test\nBlock: Subgroups\nuser: Why is a subgroup closed?\nassistant: Because of the group axioms.",
                 run_cli("conversation", "show", @conversation.uid).stdout.chomp
  end

  test "export writes messages with their tool executions to a file" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "conversation.json")
      assert_equal 0, run_cli("conversation", "export", @conversation.uid, "--output", path).status

      document = ::JSON.parse(File.read(path))
      assert_equal @course.slug, document["course"]
      assert_equal({ "id" => @block.uid, "title" => "Subgroups" }, document["block"])
      assert_equal [ "user", "assistant" ], document["messages"].pluck("role")
      assert_equal [ { "name" => "lookup", "arguments" => "{\"term\":\"closure\"}", "result" => "found", "error" => nil } ],
                   document["messages"].last["tool_executions"]
    end
  end
end
