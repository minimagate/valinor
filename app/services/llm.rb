# Which models Valinor talks to. Both are overridable from the environment and
# there is deliberately no fallback to a different model.
module Llm
  DEFAULT_MODEL = "deepseek/deepseek-v4.1-flash-1017".freeze

  module_function

  def tutor_model = ENV["OPENROUTER_MODEL"].presence || DEFAULT_MODEL
  def memory_model = ENV["OPENROUTER_MEMORY_MODEL"].presence || tutor_model
end
