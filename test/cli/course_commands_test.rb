require "test_helper"

class CourseCommandsTest < ActiveSupport::TestCase
  setup { @course = create_course }

  test "export then import into an empty database restores the course" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "aritmetica.json")
      assert_equal 0, run_cli("course", "export", @course.slug, "--output", path).status
      @course.destroy!

      assert_equal 0, run_cli("course", "import", path).status
      restored = Course.find_by_ref!("aritmetica")
      assert_equal [ "Group theory" ], restored.concepts.pluck(:title)
      assert_equal [ "Subgroups", "Lagrange's theorem" ], restored.blocks.ordered.pluck(:title)
    end
  end

  test "import --validate reports the import and leaves the database unchanged" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "aritmetica.json")
      run_cli("course", "export", @course.slug, "--output", path)
      @course.destroy!
      counts = -> { [ Course.count, Concept.count, Block.count ] }
      before = counts.call

      data = ::JSON.parse(run_cli("course", "import", path, "--validate", "--json").stdout)["data"]

      assert_equal before, counts.call
      assert_equal true, data["dry_run"]
      assert_equal "aritmetica", data["course_slug"]
    end
  end

  test "an invalid import exits 4 and the JSON error names the paths" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "broken.json")
      document = { format: "valinor.course", version: 1,
                   course: { title: "Broken", concepts: [ { title: "Group theory", blocks: [ { title: "", content: "x" } ] } ] } }
      File.write(path, ::JSON.generate(document))

      result = run_cli("course", "import", path, "--json")
      assert_equal 4, result.status
      paths = ::JSON.parse(result.stdout).dig("error", "details").pluck("path")
      assert_includes paths, "course.concepts[0].blocks[0].title"
    end
  end
end
