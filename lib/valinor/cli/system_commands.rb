require "socket"

module Valinor
  module Cli
    # `valinor start` and `valinor doctor`: running and checking the local app.
    # The OpenRouter key is read from the environment and is never printed.
    module SystemCommands
      def self.included(base)
        base.class_eval do
          desc "start", "Start Valinor at http://127.0.0.1:PORT (web server and background jobs)"
          option :port, type: :numeric, default: 3000
          def start
            port = options[:port].to_i
            warn "valinor: OPENROUTER_API_KEY is not set, so the tutor cannot answer. Run `valinor doctor`." if ENV["OPENROUTER_API_KEY"].to_s.strip.empty?
            if port_in_use?(port)
              warn "valinor: port #{port} is already in use. Try `valinor start --port #{port + 1}`"
              exit 1
            end
            puts "Valinor: http://127.0.0.1:#{port}  (Ctrl-C to stop)"
            exec({ "SOLID_QUEUE_IN_PUMA" => "1", "PORT" => port.to_s, "RAILS_ENV" => "development" },
                 File.join(Rails.root, "bin/rails"), "server", "-b", "127.0.0.1", "-p", port.to_s)
          end

          desc "doctor", "Check the database, calculator, API key and model"
          option :json, type: :boolean
          def doctor
            checks = Doctor.new.run
            if options[:json]
              puts JSON.pretty_generate(ok: checks.all? { |c| c[:ok] }, data: { checks: checks })
            else
              checks.each { |c| puts "#{c[:ok] ? '✓' : '✗'} #{c[:name]}: #{c[:message]}" }
            end
            exit 1 unless checks.all? { |c| c[:ok] }
          end

          no_commands do
            def port_in_use?(port)
              TCPSocket.new("127.0.0.1", port).close
              true
            rescue Errno::ECONNREFUSED
              false
            end
          end
        end
      end
    end

    class Doctor
      def run
        [ database, calculator, *api_checks ]
      end

      private

      def database
        pending = ActiveRecord::Base.connection_pool.migration_context.needs_migration?
        pending ? check("Database", false, "migrations are pending. Run `valinor setup`") : check("Database", true, "ready (#{Course.count} courses)")
      rescue StandardError => error
        check("Database", false, "#{error.class}: #{error.message.truncate(120)}")
      end

      def calculator
        return check("Calculator", false, "SymPy is not installed. Run `valinor setup`") unless Calculator.available?

        result = Calculator.call("operation" => "evaluate", "expression" => "2+2")
        result.ok && result.result == "4" ? check("Calculator", true, "SymPy works") : check("Calculator", false, result.error.to_s)
      end

      def api_checks
        if ENV["OPENROUTER_API_KEY"].to_s.strip.empty?
          return [ check("OpenRouter key", false, "OPENROUTER_API_KEY is not set in this shell. Export it, then restart Valinor") ]
        end

        client = Llm::OpenRouter::Client.new
        key = begin
          client.key_valid? ? check("OpenRouter key", true, "present and accepted") : check("OpenRouter key", false, "OpenRouter rejected the key")
        rescue Valinor::Error, SystemCallError, SocketError, Timeout::Error => error
          check("OpenRouter key", false, "could not verify: #{error.message}")
        end
        [ key, *model_checks(client) ]
      end

      def model_checks(client)
        [ [ "Tutor model", Llm.tutor_model, true ], [ "Memory model", Llm.memory_model, false ] ].uniq { |_, id, _| id }.map do |name, id, needs_tools|
          info = client.model_info(id)
          if info.nil?
            check(name, false, "#{id} is not available on OpenRouter. Set OPENROUTER_MODEL or OPENROUTER_MEMORY_MODEL")
          elsif needs_tools && !Array(info["supported_parameters"]).include?("tools")
            check(name, false, "#{id} does not support tool calling")
          else
            check(name, true, id)
          end
        rescue Valinor::Error, SystemCallError, SocketError, Timeout::Error => error
          check(name, false, "could not verify #{id}: #{error.message}")
        end
      end

      def check(name, ok, message) = { name: name, ok: ok, message: message }
    end
  end
end
