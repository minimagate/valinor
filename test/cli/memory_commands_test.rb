require "test_helper"

class MemoryCommandsTest < ActiveSupport::TestCase
  setup { @course = create_course(title: "Aritmetica") }

  def valid_memory = Memory::Schema.empty(:course).except("schema_version").merge("general_state" => "Solid on groups.")

  test "show on an empty memory says so" do
    result = run_cli("memory", "show", "aritmetica")
    assert_equal 0, result.status
    assert_match(/nothing recorded yet/, result.stdout)
  end

  test "update appends a validated version, show and history reflect it" do
    path = File.join(Dir.mktmpdir, "memory.json")
    File.write(path, valid_memory.to_json)
    assert_equal 0, run_cli("memory", "update", "aritmetica", "--file", path).status
    shown = JSON.parse(run_cli("memory", "show", "aritmetica", "--json").stdout)
    assert_equal 1, shown["data"]["version"]
    assert_equal "Solid on groups.", shown["data"]["content"]["general_state"]
    history = JSON.parse(run_cli("memory", "history", "aritmetica", "--json").stdout)
    assert_equal [ "manual" ], history["data"].map { |v| v["source"] }
  end

  test "update rejects content that breaks the schema and keeps the old version" do
    path = File.join(Dir.mktmpdir, "memory.json")
    File.write(path, valid_memory.merge("general_state" => "x" * 5000).to_json)
    result = run_cli("memory", "update", "aritmetica", "--file", path)
    assert_equal 4, result.status
    assert_equal 0, Memory.for(@course).current_number
  end

  test "update reports unreadable JSON as invalid input" do
    path = File.join(Dir.mktmpdir, "memory.json")
    File.write(path, "{not json")
    assert_equal 4, run_cli("memory", "update", "aritmetica", "--file", path).status
  end

  test "reset needs confirmation, then appends an empty version and keeps history" do
    Memory.for(@course).append_version!(Memory::Schema.normalize(valid_memory, :course), source: "manual")
    assert_equal 5, run_cli("memory", "reset", "aritmetica").status
    assert_equal 1, Memory.for(@course).current_number

    assert_equal 0, run_cli("memory", "reset", "aritmetica", "--yes").status
    memory = Memory.for(@course)
    assert_equal 2, memory.current_number
    assert_equal "reset", memory.current_version.source
    assert Memory::Schema.blank?(memory.content, :course)
    assert_equal "Solid on groups.", memory.versions.first.content["general_state"]
  end

  test "export writes the current memory" do
    Memory.for(@course).append_version!(Memory::Schema.normalize(valid_memory, :course), source: "manual")
    out = File.join(Dir.mktmpdir, "out.json")
    assert_equal 0, run_cli("memory", "export", "aritmetica", "--output", out).status
    assert_equal "Solid on groups.", JSON.parse(File.read(out))["general_state"]
  end

  test "global memory has its own show and update" do
    assert_match(/nothing recorded yet/, run_cli("memory", "global").stdout)
    path = File.join(Dir.mktmpdir, "g.json")
    File.write(path, Memory::Schema.empty(:global).except("schema_version").merge("explanation_styles" => [ "Examples first." ]).to_json)
    assert_equal 0, run_cli("memory", "update", "--global", "--file", path).status
    assert_equal [ "Examples first." ], Memory.global.content["explanation_styles"]
  end

  test "an unknown course is not found" do
    assert_equal 3, run_cli("memory", "show", "nope").status
  end
end
