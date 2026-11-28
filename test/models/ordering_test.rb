require "test_helper"

class OrderingTest < ActiveSupport::TestCase
  test "records are appended in dense order" do
    course = create_course
    assert_equal [ 1, 2 ], course.concepts.first.blocks.map(&:position)
  end

  test "moving a concept renumbers its siblings" do
    course = create_course(concepts: { "A" => [], "B" => [], "C" => [] })
    course.concepts.find_by(title: "C").move_to(1)
    assert_equal %w[C A B], course.concepts.reload.map(&:title)
    assert_equal [ 1, 2, 3 ], course.concepts.map(&:position)
  end

  test "moving past the end clamps" do
    course = create_course(concepts: { "A" => [], "B" => [] })
    course.concepts.first.move_to(99)
    assert_equal %w[B A], course.concepts.reload.map(&:title)
  end

  test "moving a block to another concept closes the gap behind it" do
    course = create_course(concepts: { "A" => %w[a1 a2 a3], "B" => %w[b1] })
    a, b = course.concepts.to_a
    a.blocks.find_by(title: "a1").move_to(1, parent_id: b.id)
    assert_equal %w[a1 b1], b.blocks.reload.map(&:title)
    assert_equal %w[a2 a3], a.blocks.reload.map(&:title)
    assert_equal [ 1, 2 ], a.blocks.map(&:position)
  end

  test "destroying a record closes the gap" do
    course = create_course(concepts: { "A" => [], "B" => [], "C" => [] })
    course.concepts.find_by(title: "A").destroy!
    assert_equal [ 1, 2 ], course.concepts.reload.map(&:position)
  end
end
