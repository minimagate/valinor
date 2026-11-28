require "net/http"

module Llm
  module OpenRouter
    # Talks to OpenRouter's OpenAI-compatible API and nothing else: it knows
    # nothing about tutoring, courses or memory.
    class Client
      BASE_URL = "https://openrouter.ai/api/v1".freeze
      RETRY_DELAYS = [ 0.5, 1.5 ].freeze
      RETRYABLE_STATUSES = [ 408, 429, 500, 502, 503, 504 ].freeze

      class Cancelled < StandardError; end

      def initialize(api_key: ENV["OPENROUTER_API_KEY"], read_timeout: 120)
        @api_key = api_key.to_s.strip
        @read_timeout = read_timeout
      end

      # The key must never reach logs or error output.
      def inspect = "#<#{self.class.name}>"

      # Streams one chat step. Yields each text delta as it arrives. Stop early
      # by returning true from the `cancelled` callable, which raises Cancelled
      # after the connection is closed.
      def stream(model:, messages:, tools: nil, max_tokens: 4096, cancelled: -> { false })
        body = chat_body(model, messages, max_tokens, tools: tools).merge(stream: true)
        attempts = 0
        begin
          accumulator = ChunkAccumulator.new
          post("/chat/completions", body) do |response|
            raise_http_error(response, model) unless response.is_a?(Net::HTTPSuccess)

            parser = SseParser.new
            response.read_body do |chunk|
              parser.feed(chunk) do |event|
                next if event == SseParser::DONE

                text = accumulator.add(JSON.parse(event))
                yield text if text && block_given?
              end
              raise Cancelled if cancelled.call
            end
          end
          accumulator.response
        rescue Valinor::Error::Upstream, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNRESET => error
          # Retrying is only safe before the user has seen any text.
          raise error unless retryable?(error) && accumulator.response.content.empty? && (delay = RETRY_DELAYS[attempts])

          attempts += 1
          sleep delay
          retry
        end
      rescue Net::OpenTimeout, Net::ReadTimeout
        raise Valinor::Error::Upstream, "OpenRouter did not respond in time"
      rescue SocketError, Errno::ECONNRESET, Errno::ECONNREFUSED
        raise Valinor::Error::Upstream, "Could not reach OpenRouter. Check your network connection"
      end

      # One non-streaming call that must answer with JSON matching `schema`.
      def json(model:, messages:, schema:, name:, max_tokens: 4096)
        body = chat_body(model, messages, max_tokens).merge(
          response_format: { type: "json_schema", json_schema: { name: name, strict: true, schema: schema } }
        )
        text = nil
        post("/chat/completions", body) do |response|
          raise_http_error(response, model) unless response.is_a?(Net::HTTPSuccess)

          payload = JSON.parse(response.body)
          raise Valinor::Error::Upstream, "OpenRouter: #{payload.dig('error', 'message')}" if payload["error"]

          text = payload.dig("choices", 0, "message", "content")
        end
        JSON.parse(text.to_s)
      rescue JSON::ParserError
        raise Valinor::Error::Upstream, "The model did not return valid JSON"
      end

      # For `valinor doctor`: is the key accepted?
      def key_valid?
        get("/key") { |response| response.is_a?(Net::HTTPSuccess) }
      end

      # For `valinor doctor`: does the model exist in the catalog, and can it call tools?
      def model_info(model)
        get("/models") do |response|
          raise_http_error(response, model) unless response.is_a?(Net::HTTPSuccess)

          JSON.parse(response.body)["data"].find { |entry| entry["id"] == model }
        end
      end

      private

      def chat_body(model, messages, max_tokens, tools: nil)
        body = { model: model, messages: messages, max_tokens: max_tokens,
                 # Never route to a provider that silently ignores tools or response_format.
                 provider: { require_parameters: true } }
        body[:tools] = tools if tools.present?
        body
      end

      def post(path, body, &block)
        request(Net::HTTP::Post.new(uri(path)).tap { |req| req.body = body.to_json }, &block)
      end

      def get(path, &block)
        request(Net::HTTP::Get.new(uri(path)), &block)
      end

      def request(req, &block)
        raise Valinor::Error::Upstream, "OPENROUTER_API_KEY is not set. Export it in the shell that starts Valinor" if @api_key.empty?

        req["Authorization"] = "Bearer #{@api_key}"
        req["Content-Type"] = "application/json"
        req["X-Title"] = "Valinor"
        Net::HTTP.start(req.uri.host, req.uri.port, use_ssl: true, open_timeout: 10, read_timeout: @read_timeout) do |http|
          value = nil
          http.request(req) { |response| value = block.call(response) }
          value
        end
      end

      def uri(path) = URI("#{BASE_URL}#{path}")

      def raise_http_error(response, model)
        body = response.body.to_s
        detail = JSON.parse(body).dig("error", "message") rescue body.truncate(200)
        message = case response.code.to_i
        when 401, 403 then "OpenRouter rejected the API key (#{detail}). Check OPENROUTER_API_KEY"
        when 402 then "OpenRouter says the account is out of credits (#{detail})"
        when 400, 404 then "OpenRouter refused the request for model #{model}: #{detail}. Set OPENROUTER_MODEL to another model id"
        else "OpenRouter error #{response.code}: #{detail}"
        end
        error = Valinor::Error::Upstream.new(message)
        error.define_singleton_method(:http_status) { response.code.to_i }
        raise error
      end

      def retryable?(error)
        return true unless error.respond_to?(:http_status)

        RETRYABLE_STATUSES.include?(error.http_status)
      end
    end
  end
end
