require "json"

module Valinor
  module Cli
    # Shared behaviour for every command group: the --json envelope, error to
    # exit-code mapping (docs/cli.md) and confirmation of destructive actions.
    class Base < Thor
      class_option :json, type: :boolean, desc: "Print machine-readable JSON"

      def self.exit_on_failure? = true

      no_commands do
        # Wraps a command body. Domain errors become a message (or JSON error) and an exit code.
        def run
          yield
        rescue Valinor::Error => error
          fail_with(error.code, error.message, error.details, error.exit_code)
        rescue ActiveRecord::RecordInvalid => error
          fail_with("invalid", error.message, nil, 4)
        end

        # Prints `data` as the JSON envelope, or `text` for humans.
        def respond(data, text = nil)
          if options[:json]
            puts JSON.pretty_generate(ok: true, data: data)
          else
            puts(text || JSON.pretty_generate(data))
          end
        end

        def confirm!(question)
          return if options[:yes]
          raise Valinor::Error::Conflict, "Confirmation required: #{question} Pass --yes to proceed" unless $stdin.tty? && !options[:json]

          raise Valinor::Error::Conflict, "Cancelled" unless yes?("#{question} [y/N]")
        end

        # Reads the statement or document from --file (or "-" for stdin).
        def read_input(path)
          path == "-" ? $stdin.read : File.read(path)
        rescue Errno::ENOENT
          raise Valinor::Error::NotFound, "File not found: #{path}"
        end

        def write_output(text, path)
          path ? File.write(path, text) : puts(text)
        end

        def position_option = options[:position]&.to_i
      end

      private

      def fail_with(code, message, details, exit_code)
        if options[:json]
          puts JSON.pretty_generate(ok: false, error: { code: code, message: message, details: details })
        else
          warn "valinor: #{message}"
          Array(details).each { |detail| warn "  #{detail[:path]}: #{detail[:message]}" if detail.is_a?(Hash) }
        end
        exit exit_code
      end
    end
  end
end
