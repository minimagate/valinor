# One tutor reply: stream a model step, run any tools it asks for, and repeat
# until it answers in text. Bounded, so a confused model cannot loop forever.
module Tutor
  class Turn
    MAX_STEPS = 6

    def initialize(message, stream:, client: Llm::OpenRouter::Client.new, model: Llm.tutor_model)
      @message = message
      @conversation = message.conversation
      @stream = stream
      @client = client
      @model = model
      @tools = Tools.new(@conversation.course)
    end

    # Returns :complete or :stopped. Raises Valinor::Error::Upstream on provider trouble.
    def call
      messages = Prompt.new(@conversation, up_to: @message).messages
      MAX_STEPS.times do |step|
        @stream.separate if step.positive?
        last_chance = step == MAX_STEPS - 1
        response = @client.stream(model: @model, messages: messages, tools: (Tools::DEFINITIONS unless last_chance),
                                  cancelled: -> { @stream.stopped? }) { |text| @stream.append(text) }
        return :complete unless response.tool_calls?

        messages << assistant_call(response)
        response.tool_calls.each { |call| messages << run_tool(call) }
        @stream.flush(force: true)
      end
      :complete
    rescue Llm::OpenRouter::Client::Cancelled
      :stopped
    end

    private

    def assistant_call(response)
      { role: "assistant", content: response.content.presence,
        tool_calls: response.tool_calls.map { |c| { id: c.id, type: "function", function: { name: c.name, arguments: c.arguments } } } }
    end

    def run_tool(call)
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = @tools.call(call.name, call.arguments)
      @message.tool_executions.create!(call_id: call.id.presence || SecureRandom.hex(6), name: call.name, arguments: call.arguments.to_s,
                                       result: result.text, error: result.error,
                                       duration_ms: ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round)
      { role: "tool", tool_call_id: call.id, content: result.error ? "Error: #{result.error}" : result.text }
    end
  end
end
