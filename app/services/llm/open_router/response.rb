module Llm
  module OpenRouter
    # A completed chat step: assistant text, any tool calls the model asked
    # for, and why it stopped.
    Response = Data.define(:content, :tool_calls, :finish_reason, :usage) do
      def tool_calls? = tool_calls.any?
    end
  end
end
