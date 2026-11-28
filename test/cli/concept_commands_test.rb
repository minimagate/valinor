require "test_helper"

class ConceptCommandsTest < ActiveSupport::TestCase
  setup do
    @course = create_course(concepts: { "Group theory" => [ "Subgroups" ], "Rings" => [], "Fields" => [] })
    @group, @rings, @fields = @course.concepts.ordered.to_a
  end

  test "create adds a concept at the end by default and at a given position" do
    result = cli_json("concept", "create", @course.slug, "Modules")
    assert_equal 4, Concept.find_by_uid!(result["data"]["id"]).position

    run_cli("concept", "create", @course.slug, "Lattices", "--position", "1")
    assert_equal [ "Lattices", "Group theory", "Rings", "Fields", "Modules" ], @course.concepts.reload.ordered.pluck(:title)
  end

  test "move renumbers the course's concepts" do
    assert_equal 0, run_cli("concept", "move", @fields.uid, "--position", "1").status
    assert_equal [ "Fields", "Group theory", "Rings" ], @course.concepts.reload.ordered.pluck(:title)
    assert_equal [ 1, 2, 3 ], @course.concepts.reload.ordered.pluck(:position)
  end

  test "update changes the title and keeps the uid" do
    result = cli_json("concept", "update", @rings.uid, "--title", "Rings and fields")
    assert_equal "Rings and fields", result["data"]["title"]
    assert_equal @rings.uid, @rings.reload.uid
  end

  test "show lists the blocks of a concept" do
    result = cli_json("concept", "show", @group.uid)
    assert_equal [ "Subgroups" ], result["data"]["block_list"].pluck("title")
  end

  test "delete refuses a concept that still has blocks, with exit status 5" do
    result = run_cli("concept", "delete", @group.uid, "--yes")
    assert_equal 5, result.status
    assert Concept.exists?(@group.id)
  end

  test "delete with --with-blocks --yes removes the concept and its blocks" do
    assert_difference -> { Block.count }, -1 do
      assert_equal 0, run_cli("concept", "delete", @group.uid, "--with-blocks", "--yes").status
    end
    assert_not Concept.exists?(@group.id)
    assert_equal [ 1, 2 ], @course.concepts.reload.ordered.pluck(:position)
  end

  test "delete without --yes and without a terminal refuses with exit status 5" do
    result = without_terminal { run_cli("concept", "delete", @rings.uid) }
    assert_equal 5, result.status
    assert_match(/--yes/, result.stderr)
    assert Concept.exists?(@rings.id)
  end
end
