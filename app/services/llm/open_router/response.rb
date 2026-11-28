module Llm
  module OpenRouter
    # A completed chat step: assistant text, any tool calls the model asked
    # for, and why it stopped.
    Response = Data.define(:content, :tool_calls, :finish_reason, :usage) do
      def tool_calls? = tool_calls.any?
    end

    ToolCall = Data.define(:id, :name, :arguments) # arguments is the raw JSON text the model sent

    # Folds streamed chat.completion.chunk payloads into a Response.
    class ChunkAccumulator
      def initialize
        @content = +""
        @calls = {}
        @finish_reason = nil
        @usage = nil
      end

      # Returns the text delta carried by this chunk, if any.
      def add(chunk)
        raise_stream_error(chunk["error"]) if chunk["error"]

        @usage = chunk["usage"] if chunk["usage"]
        choice = chunk.dig("choices", 0) or return
        @finish_reason = choice["finish_reason"] if choice["finish_reason"]
        delta = choice["delta"] || {}
        Array(delta["tool_calls"]).each { |call| add_tool_call(call) }
        text = delta["content"]
        @content << text if text.present?
        text.presence
      end

      def response
        calls = @calls.sort.map { |_, call| ToolCall.new(id: call[:id], name: call[:name], arguments: call[:arguments]) }
        Response.new(content: @content, tool_calls: calls, finish_reason: @finish_reason, usage: @usage)
      end

      private

      # Tool calls arrive in fragments keyed by index; the id and name come first.
      def add_tool_call(fragment)
        call = (@calls[fragment["index"] || 0] ||= { id: nil, name: +"", arguments: +"" })
        call[:id] ||= fragment["id"]
        call[:name] << fragment.dig("function", "name").to_s
        call[:arguments] << fragment.dig("function", "arguments").to_s
      end

      def raise_stream_error(error)
        raise Valinor::Error::Upstream, "OpenRouter stopped the response: #{error['message'] || error.to_json}"
      end
    end
  end
end
