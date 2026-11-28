require "test_helper"

class CourseTest < ActiveSupport::TestCase
  test "slug is derived from the title and made unique" do
    assert_equal "analisi-i", Course.create!(title: "Analisi I").slug
    assert_equal "analisi-i-2", Course.create!(title: "Analisi I").slug
  end

  test "slug stays fixed when the title changes" do
    course = Course.create!(title: "Aritmetica")
    course.update!(title: "Aritmetica I")
    assert_equal "aritmetica", course.slug
  end

  test "courses are found by slug or uid, and the error is explicit" do
    course = Course.create!(title: "Geometria")
    assert_equal course, Course.find_by_ref!("geometria")
    assert_equal course, Course.find_by_ref!(course.uid)
    assert_raises(Valinor::Error::NotFound) { Course.find_by_ref!("missing") }
  end

  test "a concept with blocks is not removed without being asked" do
    concept = create_course.concepts.first
    assert_raises(Valinor::Error::Conflict) { concept.remove! }
    concept.remove!(with_blocks: true)
    assert_not Concept.exists?(concept.id)
  end

  test "destroying a course removes everything it owns" do
    course = create_course
    Conversation.create!(course: course, block: course.blocks.first).messages.create!(role: "user", content: "Hi")
    Memory.for(course).append_version!(Memory::Schema.empty(:course), source: "manual")
    course.destroy!
    assert_equal 0, [ Concept, Block, Conversation, Message, Memory, MemoryVersion ].sum(&:count)
  end
end
