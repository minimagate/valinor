require "thor"

module Valinor
  # Entry point for `valinor`. Commands call the same application services as
  # the web interface; there is no separate API.
  module Cli
    class Main < Thor
      def self.exit_on_failure? = true

      desc "course SUBCOMMAND", "Create, import, export and manage courses"
      subcommand "course", CourseCommands

      desc "concept SUBCOMMAND", "Create, move and manage concepts within a course"
      subcommand "concept", ConceptCommands

      desc "block SUBCOMMAND", "Create, edit, move, learn and manage blocks"
      subcommand "block", BlockCommands

      desc "progress SUBCOMMAND", "Show explicit learning progress"
      subcommand "progress", ProgressCommands

      desc "conversation SUBCOMMAND", "List, show and export conversations"
      subcommand "conversation", ConversationCommands

      desc "memory SUBCOMMAND", "Show, consolidate, edit and reset learning memory"
      subcommand "memory", MemoryCommands

      desc "setup", "Install gems, the Python calculator and the database"
      def setup = nil # handled in bin/valinor before Rails loads

      include SystemCommands

      def self.help(shell, subcommand = false)
        super
        shell.say "\nRun `valinor help COMMAND` for details. Add --json for machine-readable output."
      end
    end

    # Runs the CLI and maps usage errors to exit code 2.
    def self.start(argv)
      Main.start(argv, debug: true)
    rescue Thor::Error => error
      json = argv.include?("--json")
      json ? puts(JSON.pretty_generate(ok: false, error: { code: "usage", message: error.message })) : warn("valinor: #{error.message}")
      exit 2
    end
  end
end
