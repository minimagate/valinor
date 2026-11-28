module Llm
  module OpenRouter
    # Incremental Server-Sent Events parser. Feed it raw chunks as they arrive
    # (events may be split anywhere); it yields the data payload of each event.
    # Comment lines (": OPENROUTER PROCESSING") are ignored.
    class SseParser
      DONE = :done

      def initialize
        @buffer = +""
      end

      def feed(chunk)
        @buffer << chunk
        while (line_end = @buffer.index("\n"))
          line = @buffer.slice!(0..line_end).strip
          next unless line.start_with?("data:")

          payload = line.delete_prefix("data:").strip
          yield(payload == "[DONE]" ? DONE : payload)
        end
      end
    end
  end
end
