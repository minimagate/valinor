require "test_helper"

module Courses
  class ImportExportTest < ActiveSupport::TestCase
    def document(title: "Aritmetica", blocks: [ { "title" => "Lagrange's theorem", "content" => "Let \\(G\\) be finite.\n\n$$|G|=[G:H]|H|$$", "source" => "Lecture 4" } ])
      { "format" => "valinor.course", "version" => 1,
        "course" => { "title" => title, "concepts" => [ { "title" => "Group theory", "blocks" => blocks } ] } }
    end

    test "import creates the course with order and formatting preserved" do
      summary = Importer.new(document).call
      block = Course.find_by_ref!(summary.course_slug).blocks.first
      assert_equal "Let \\(G\\) be finite.\n\n$$|G|=[G:H]|H|$$", block.content
      assert_equal "Lecture 4", block.source
      assert_equal({ course: 1, concept: 1, block: 1 }, summary.created)
    end

    test "export then import round-trips into an empty database" do
      course = create_course
      course.blocks.first.learn!
      exported = Exporter.new(course).call
      course.destroy!

      Importer.new(exported).call
      assert_equal exported, Exporter.new(Course.find_by_ref!("aritmetica")).call
      assert_equal exported.dig("course", "concepts", 0, "blocks", 0, "id"), Block.first.uid
      assert_not Block.first.learned?, "progress is not part of a content export"
    end

    test "progress is exported and imported only when asked" do
      course = create_course
      course.blocks.first.learn!
      with_progress = Exporter.new(course, include_progress: true).call
      assert_equal true, with_progress.dig("course", "concepts", 0, "blocks", 0, "learned")
      course.destroy!

      Importer.new(with_progress, include_progress: true).call
      assert Block.order(:position).first.learned?
    end

    test "a repeated import is refused instead of duplicating content" do
      Importer.new(document).call
      assert_raises(Valinor::Error::Conflict) { Importer.new(document).call }
      assert_equal 1, Block.count
    end

    test "merge updates matching blocks by title and adds new ones without deleting" do
      Importer.new(document).call
      edited = document(blocks: [ { "title" => "Lagrange's theorem", "content" => "Edited." }, { "title" => "Cosets", "content" => "New." } ])
      summary = Importer.new(edited, merge: true).call

      assert_equal %w[Lagrange's\ theorem Cosets], Block.order(:position).map(&:title)
      assert_equal "Edited.", Block.find_by(title: "Lagrange's theorem").content
      assert_equal({ block: 1 }, summary.created)
      assert_equal 1, Course.count
    end

    test "merge flags a learned block whose statement changed" do
      Importer.new(document).call
      block = Block.first
      block.learn!
      summary = Importer.new(document(blocks: [ { "id" => block.uid, "title" => "Lagrange's theorem", "content" => "Different." } ]), merge: true).call
      assert_equal [ block.uid ], summary.changed_since_learned
      assert block.reload.learned?
      assert block.changed_since_learned?
    end

    test "merge matches blocks by id and can move them between concepts" do
      course = create_course(concepts: { "A" => [ "x" ], "B" => [] })
      exported = Exporter.new(course).call
      moved = exported["course"]["concepts"][0]["blocks"].shift
      exported["course"]["concepts"][1]["blocks"] << moved
      Importer.new(exported, merge: true).call
      assert_equal [ "x" ], course.concepts.find_by(title: "B").blocks.map(&:title)
    end

    test "validation reports every problem with its path and changes nothing" do
      bad = document(blocks: [ { "title" => "", "content" => "ok" }, { "title" => "Fine", "id" => "nonsense" } ])
      error = assert_raises(Valinor::Error::Invalid) { Importer.new(bad).call }
      paths = error.details.map { |detail| detail[:path] }
      assert_includes paths, "course.concepts[0].blocks[0].title"
      assert_includes paths, "course.concepts[0].blocks[1].content"
      assert_includes paths, "course.concepts[0].blocks[1].id"
      assert_equal 0, Course.count
    end

    test "dry run reports what would happen and rolls back" do
      summary = Importer.new(document).call(dry_run: true)
      assert_equal 1, summary.created[:block]
      assert_equal 0, Course.count
    end
  end
end
