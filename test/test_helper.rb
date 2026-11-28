ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"

WebMock.disable_net_connect!

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    # A small course used across tests. Nothing is seeded into the real app.
    def create_course(title: "Aritmetica", concepts: { "Group theory" => [ "Subgroups", "Lagrange's theorem" ] })
      course = Course.create!(title: title)
      concepts.each do |concept_title, block_titles|
        concept = course.concepts.create!(title: concept_title)
        block_titles.each { |block_title| concept.blocks.create!(title: block_title, content: "Statement of #{block_title}.") }
      end
      course
    end

    CliResult = Struct.new(:stdout, :stderr, :status)

    # Runs the CLI in-process. A call that exits (SystemExit) reports its status.
    def run_cli(*args)
      stdout, stderr, status = StringIO.new, StringIO.new, 0
      original_stdout, original_stderr = $stdout, $stderr
      $stdout, $stderr = stdout, stderr
      begin
        Valinor::Cli.start(args)
      rescue SystemExit => exit_error
        status = exit_error.status
      ensure
        $stdout, $stderr = original_stdout, original_stderr
      end
      CliResult.new(stdout.string, stderr.string, status)
    end

    def cli_json(*args)
      ::JSON.parse(run_cli(*args, "--json").stdout)
    end

    # Makes $stdin a non-terminal for the block, so confirmations refuse.
    def without_terminal
      original_stdin, $stdin = $stdin, StringIO.new
      yield
    ensure
      $stdin = original_stdin
    end
  end
end
