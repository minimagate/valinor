require "test_helper"

class BlockCommandsTest < ActiveSupport::TestCase
  setup do
    @course = create_course(concepts: { "Group theory" => [ "Subgroups", "Lagrange's theorem" ], "Rings" => [ "Ideals" ] })
    @group, @rings = @course.concepts.ordered.to_a
    @subgroups, @lagrange = @group.blocks.ordered.to_a
    @ideals = @rings.blocks.first
  end

  test "create takes the statement from --content" do
    result = cli_json("block", "create", @group.uid, "--title", "Cosets", "--content", "Cosets partition G.", "--source", "Lecture 5")
    block = Block.find_by_uid!(result["data"]["id"])
    assert_equal "Cosets partition G.", block.content
    assert_equal "Lecture 5", block.source
    assert_equal @group, block.concept
  end

  test "create takes the statement from --file" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "statement.md")
      File.write(path, "Let \\(G\\) be finite.")
      assert_equal 0, run_cli("block", "create", @group.uid, "--title", "Order", "--file", path, "--position", "1").status
    end
    assert_equal "Order", @group.blocks.reload.ordered.first.title
  end

  test "create reads the statement from stdin with --file -" do
    original_stdin, $stdin = $stdin, StringIO.new("Read from stdin.")
    run_cli("block", "create", @group.uid, "--title", "Stdin", "--file", "-")
    assert_equal "Read from stdin.", @group.blocks.reload.last.content
  ensure
    $stdin = original_stdin
  end

  test "create without --file or --content is an invalid request" do
    result = run_cli("block", "create", @group.uid, "--title", "Empty", "--json")
    assert_equal 4, result.status
    assert_equal "invalid", ::JSON.parse(result.stdout).dig("error", "code")
  end

  test "update changes the statement and keeps the uid" do
    uid = @subgroups.uid
    result = cli_json("block", "update", uid, "--title", "Subgroup", "--content", "A subset closed under the operation.")
    assert_equal uid, result["data"]["id"]
    assert_equal "Subgroup", @subgroups.reload.title
    assert_equal "A subset closed under the operation.", @subgroups.content
  end

  test "move places a block at a position within its concept" do
    run_cli("block", "move", @lagrange.uid, "--position", "1")
    assert_equal [ "Lagrange's theorem", "Subgroups" ], @group.blocks.reload.ordered.pluck(:title)
  end

  test "move into another concept of the same course" do
    assert_equal 0, run_cli("block", "move", @subgroups.uid, "--concept", @rings.uid, "--position", "1").status
    assert_equal @rings, @subgroups.reload.concept
    assert_equal [ "Subgroups", "Ideals" ], @rings.blocks.reload.ordered.pluck(:title)
    assert_equal [ "Lagrange's theorem" ], @group.blocks.reload.ordered.pluck(:title)
    assert_equal [ 1 ], @group.blocks.reload.pluck(:position)
  end

  test "move into a concept of another course is invalid" do
    other = create_course(title: "Geometria", concepts: { "Planes" => [] })
    result = run_cli("block", "move", @subgroups.uid, "--concept", other.concepts.first.uid, "--position", "1")
    assert_equal 4, result.status
    assert_equal @group, @subgroups.reload.concept
  end

  test "learn and unlearn set and clear the learned mark" do
    assert_equal true, cli_json("block", "learn", @subgroups.uid)["data"]["learned"]
    assert @subgroups.reload.learned?
    assert_equal false, cli_json("block", "unlearn", @subgroups.uid)["data"]["learned"]
    assert_not @subgroups.reload.learned?
  end

  test "show reports a block edited after it was learned" do
    run_cli("block", "learn", @subgroups.uid)
    run_cli("block", "update", @subgroups.uid, "--content", "A different statement.")

    assert_equal true, cli_json("block", "show", @subgroups.uid)["data"]["changed_since_learned"]
    assert_includes run_cli("block", "show", @subgroups.uid).stdout, "Changed since marked learned"
  end

  test "delete removes the block and keeps its conversations" do
    conversation = Conversation.create!(course: @course, block: @ideals)
    assert_equal 0, run_cli("block", "delete", @ideals.uid, "--yes").status
    assert_not Block.exists?(@ideals.id)
    assert conversation.reload.block_removed?
  end
end
