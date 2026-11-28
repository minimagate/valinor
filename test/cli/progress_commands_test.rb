require "test_helper"

class ProgressCommandsTest < ActiveSupport::TestCase
  setup do
    @course = create_course(concepts: { "Group theory" => [ "Subgroups", "Lagrange's theorem" ], "Rings" => [ "Ideals" ] })
    @subgroups = Block.find_by!(title: "Subgroups")
    @subgroups.learn!
  end

  test "show reports learned counts per concept and block" do
    data = cli_json("progress", "show", @course.slug)["data"]

    assert_equal @course.slug, data["course"]
    assert_equal 1, data["learned"]
    assert_equal 3, data["total"]
    group = data["concepts"].first
    assert_equal [ "Group theory", 1, 2 ], [ group["title"], group["learned"], group["total"] ]
    assert_equal({ "id" => @subgroups.uid, "title" => "Subgroups", "learned" => true, "changed_since_learned" => false },
                 group["blocks"].first)
  end

  test "show marks blocks changed since learned in the text output" do
    @subgroups.update!(content: "Edited statement.")
    output = run_cli("progress", "show", @course.slug).stdout

    assert_includes output, "Group theory  1/2"
    assert_includes output, "✓ Subgroups (changed since learned)"
    assert_includes output, "Rings  0/1"
  end
end
