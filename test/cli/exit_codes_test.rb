require "test_helper"

class ExitCodesTest < ActiveSupport::TestCase
  setup do
    @course = create_course
    @block = @course.blocks.first
  end

  test "an unknown id exits 3" do
    result = run_cli("concept", "show", "cpt_doesnotexist")
    assert_equal 3, result.status
    assert_match(/No concept with id cpt_doesnotexist/, result.stderr)
  end

  test "an id of the wrong kind names the expected prefix" do
    result = run_cli("concept", "show", @block.uid)
    assert_equal 3, result.status
    assert_match(/concept ids start with cpt_/, result.stderr)
  end

  test "a missing argument is a usage error with exit status 2" do
    assert_equal 2, run_cli("concept", "show").status
    assert_equal 2, run_cli("concept", "move", @course.concepts.first.uid).status
    assert_equal 2, run_cli("block", "create", @course.concepts.first.uid, "--content", "x").status
  end

  test "an unknown command is a usage error with exit status 2" do
    assert_equal 2, run_cli("concept", "frobnicate").status
  end

  test "a usage error in JSON mode reports the usage code" do
    result = run_cli("concept", "update", @course.concepts.first.uid, "--json")
    assert_equal 2, result.status
    assert_equal "usage", ::JSON.parse(result.stdout).dig("error", "code")
  end
end
