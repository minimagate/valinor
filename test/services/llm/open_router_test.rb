require "test_helper"

class OpenRouterTest < ActiveSupport::TestCase
  KEY = "sk-or-test-SECRET-123".freeze
  URL = "https://openrouter.ai/api/v1/chat/completions".freeze

  def client = Llm::OpenRouter::Client.new(api_key: KEY).tap { |c| c.define_singleton_method(:sleep) { |_| nil } }

  def chunk(delta = {}, finish: nil, usage: nil, **extra)
    data = { "choices" => [ { "delta" => delta, "finish_reason" => finish } ] }.merge(extra)
    data["usage"] = usage if usage
    "data: #{data.to_json}\n\n"
  end

  def sse(*events) = events.join + "data: [DONE]\n\n"

  def stub_stream(*events) = stub_request(:post, URL).to_return(status: 200, body: sse(*events))

  test "parser reassembles events split across chunks and skips comments" do
    parser = Llm::OpenRouter::SseParser.new
    seen = []
    [ ": OPENROUTER PROCESSING\n\nda", "ta: {\"a\":", "1}\n\ndata: [DO", "NE]\n\n" ].each { |piece| parser.feed(piece) { |e| seen << e } }
    assert_equal [ '{"a":1}', Llm::OpenRouter::SseParser::DONE ], seen
  end

  test "streams text deltas and returns the full response with usage" do
    stub_stream(chunk({ "content" => "Hel" }), chunk({ "content" => "lo" }), chunk({}, finish: "stop"), chunk({}, finish: "stop", usage: { "total_tokens" => 9 }))
    deltas = []
    response = client.stream(model: "m", messages: []) { |text| deltas << text }
    assert_equal %w[Hel lo], deltas
    assert_equal "Hello", response.content
    assert_equal "stop", response.finish_reason
    assert_equal 9, response.usage["total_tokens"]
    assert_not response.tool_calls?
  end

  test "assembles tool calls from fragments under different indexes" do
    stub_stream(
      chunk({ "tool_calls" => [ { "index" => 0, "id" => "call_a", "function" => { "name" => "calculate", "arguments" => "{\"operation\":" } } ] }),
      chunk({ "tool_calls" => [ { "index" => 1, "id" => "call_b", "function" => { "name" => "list_blocks", "arguments" => "{}" } } ] }),
      chunk({ "tool_calls" => [ { "index" => 0, "function" => { "name" => "calculate", "arguments" => "\"gcd\"}" } } ] }),
      chunk({}, finish: "tool_calls"), chunk({}, finish: "tool_calls", usage: { "total_tokens" => 3 })
    )
    response = client.stream(model: "m", messages: [])
    assert response.tool_calls?
    assert_equal %w[calculate list_blocks], response.tool_calls.map(&:name)
    assert_equal '{"operation":"gcd"}', response.tool_calls.first.arguments
    assert_equal %w[call_a call_b], response.tool_calls.map(&:id)
  end

  test "requires providers to support the requested parameters and sends the model unchanged" do
    stub = stub_stream(chunk({ "content" => "x" }, finish: "stop")).with do |req|
      body = JSON.parse(req.body)
      body["model"] == "my/model" && body["provider"] == { "require_parameters" => true } && body["stream"] == true &&
        req.headers["Authorization"] == "Bearer #{KEY}"
    end
    client.stream(model: "my/model", messages: [])
    assert_requested stub
  end

  test "an error object inside the stream is raised" do
    stub_stream(chunk({ "content" => "partial" }), "data: #{{ 'error' => { 'message' => 'provider overloaded' } }.to_json}\n\n")
    error = assert_raises(Valinor::Error::Upstream) { client.stream(model: "m", messages: []) { } }
    assert_match(/provider overloaded/, error.message)
  end

  test "a 401 explains the problem without leaking the key" do
    stub_request(:post, URL).to_return(status: 401, body: { error: { message: "No auth credentials found" } }.to_json)
    error = assert_raises(Valinor::Error::Upstream) { client.stream(model: "m", messages: []) }
    assert_match(/API key/, error.message)
    assert_not_includes error.message, KEY
    assert_not_includes client.inspect, KEY
  end

  test "an unknown model is reported without falling back to another" do
    stub = stub_request(:post, URL).to_return(status: 404, body: { error: { message: "No endpoints found for x/y" } }.to_json)
    error = assert_raises(Valinor::Error::Upstream) { client.stream(model: "x/y", messages: []) }
    assert_match(%r{x/y.*OPENROUTER_MODEL}m, error.message)
    assert_requested stub, times: 1
  end

  test "retries a transient failure before any text has arrived" do
    stub_request(:post, URL).to_return({ status: 503, body: { error: { message: "busy" } }.to_json },
                                       { status: 200, body: sse(chunk({ "content" => "ok" }, finish: "stop")) })
    assert_equal "ok", client.stream(model: "m", messages: []).content
    assert_requested :post, URL, times: 2
  end

  test "does not retry once text has been delivered" do
    stub_request(:post, URL).to_return(status: 200, body: sse(chunk({ "content" => "partial" })) .delete_suffix("data: [DONE]\n\n") + "data: #{{ 'error' => { 'message' => 'boom' } }.to_json}\n\n")
    assert_raises(Valinor::Error::Upstream) { client.stream(model: "m", messages: []) { } }
    assert_requested :post, URL, times: 1
  end

  test "stops reading when cancelled" do
    stub_stream(chunk({ "content" => "a" }), chunk({ "content" => "b" }))
    assert_raises(Llm::OpenRouter::Client::Cancelled) { client.stream(model: "m", messages: [], cancelled: -> { true }) }
  end

  test "json returns the parsed structured answer and asks for strict json_schema" do
    stub = stub_request(:post, URL).with { |req| JSON.parse(req.body).dig("response_format", "type") == "json_schema" }
      .to_return(status: 200, body: { choices: [ { message: { content: '{"a":1}' } } ] }.to_json)
    assert_equal({ "a" => 1 }, client.json(model: "m", messages: [], schema: { type: "object" }, name: "t"))
    assert_requested stub
  end

  test "json rejects non-JSON content" do
    stub_request(:post, URL).to_return(status: 200, body: { choices: [ { message: { content: "not json" } } ] }.to_json)
    assert_raises(Valinor::Error::Upstream) { client.json(model: "m", messages: [], schema: {}, name: "t") }
  end

  test "key_valid? and model_info return the block's value" do
    stub_request(:get, "https://openrouter.ai/api/v1/key").to_return(status: 200, body: "{}").then { assert client.key_valid? }
    stub_request(:get, "https://openrouter.ai/api/v1/key").to_return(status: 401, body: "{}")
    assert_not client.key_valid?
    stub_request(:get, "https://openrouter.ai/api/v1/models").to_return(status: 200, body: { data: [ { "id" => "a/b", "supported_parameters" => [ "tools" ] } ] }.to_json)
    assert_equal [ "tools" ], client.model_info("a/b")["supported_parameters"]
    assert_nil client.model_info("missing/model")
  end

  test "a missing key is a clear error" do
    error = assert_raises(Valinor::Error::Upstream) { Llm::OpenRouter::Client.new(api_key: "").stream(model: "m", messages: []) }
    assert_match(/OPENROUTER_API_KEY/, error.message)
  end
end
