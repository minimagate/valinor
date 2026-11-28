require "open3"

# Runs mathematical computations in a separate, restricted Python process
# (lib/python/calculator.py, SymPy). The model chooses from a closed set of
# operations; nothing it sends is ever evaluated as code.
#
# The child gets a stripped environment (no API key), its own process group,
# CPU and memory limits, and is killed after TIMEOUT seconds.
class Calculator
  OPERATIONS = %w[
    evaluate simplify expand factor factorint gcd lcm mod mod_pow mod_inverse solve diff integrate
    matrix_det matrix_inverse matrix_rank matrix_transpose matrix_rref matrix_eigenvalues matrix_multiply matrix_add
  ].freeze

  TIMEOUT = 8
  MAX_REQUEST_BYTES = 10_000
  MAX_OUTPUT_BYTES = 100_000
  SCRIPT = Rails.root.join("lib/python/calculator.py")
  PYTHON = Rails.root.join(".venv/bin/python")

  Result = Data.define(:ok, :result, :latex, :approximate, :error) do
    def to_h = { ok: ok, result: result, latex: latex, approximate: approximate, error: error }.compact
  end

  def self.call(arguments) = new.call(arguments)

  def self.available? = PYTHON.exist?

  def call(arguments)
    error = problem_with(arguments)
    return failure(error) if error
    return failure("The calculator is not installed. Run `valinor setup`") unless self.class.available?

    run(arguments.to_json)
  end

  private

  def problem_with(arguments)
    return "Arguments must be an object" unless arguments.is_a?(Hash)
    return "Unknown operation #{arguments['operation'].inspect}. Choose one of: #{OPERATIONS.join(', ')}" unless OPERATIONS.include?(arguments["operation"])

    "The request is too large" if arguments.to_json.bytesize > MAX_REQUEST_BYTES
  end

  def run(input)
    env = { "PATH" => "/usr/bin:/bin", "PYTHONDONTWRITEBYTECODE" => "1" }
    Open3.popen3(env, PYTHON.to_s, "-I", SCRIPT.to_s, unsetenv_others: true, pgroup: true) do |stdin, stdout, _stderr, waiter|
      reader = Thread.new { stdout.read(MAX_OUTPUT_BYTES) }
      stdin.write(input)
      stdin.close
      unless waiter.join(TIMEOUT)
        Process.kill("KILL", -waiter.pid)
        waiter.join
        return failure("The computation took longer than #{TIMEOUT} seconds and was stopped")
      end
      parse(reader.value, waiter.value)
    end
  end

  def parse(output, status)
    data = JSON.parse(output.to_s)
    Result.new(ok: data["ok"], result: data["result"], latex: data["latex"], approximate: data["approximate"], error: data["error"])
  rescue JSON::ParserError
    # Killed by the CPU limit or crashed: there is no JSON to read.
    failure("The computation was stopped (#{status.signaled? ? 'resource limit' : "exit #{status.exitstatus}"})")
  end

  def failure(message) = Result.new(ok: false, result: nil, latex: nil, approximate: nil, error: message)
end
