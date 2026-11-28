module Valinor
  # Domain errors shared by the web application and the CLI. `exit_code` is the
  # CLI contract documented in docs/cli.md.
  class Error < StandardError
    def code = self.class.name.demodulize.underscore
    def exit_code = 1
    def details = nil

    class NotFound < Error
      def exit_code = 3
    end

    class Invalid < Error
      attr_reader :details

      def initialize(message, details: nil)
        super(message)
        @details = details
      end

      def exit_code = 4
    end

    class Conflict < Error
      def exit_code = 5
    end

    # OpenRouter or another external dependency is unavailable or refused the request.
    class Upstream < Error
      def exit_code = 6
    end
  end
end
