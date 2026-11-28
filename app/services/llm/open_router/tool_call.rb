module Llm
  module OpenRouter
    # arguments is the raw JSON text the model sent; callers must parse and validate it.
    ToolCall = Data.define(:id, :name, :arguments)
  end
end
