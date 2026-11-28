require "fileutils"
require "rbconfig"

module Valinor
  # `valinor setup`. Runs before Bundler is loaded, so it uses only the standard
  # library. Safe to run repeatedly.
  class Setup
    MIN_PYTHON = [ 3, 9 ].freeze

    def initialize(root)
      @root = root
    end

    def run
      Dir.chdir(@root) do
        step("Ruby gems") { sh("bundle", "check") || sh("bundle", "install") }
        step("Python calculator (SymPy)") { install_python_packages }
        step("Database") { sh({ "RAILS_ENV" => "development" }, "bin/rails", "db:prepare") }
      end
      puts "\nValinor is ready. Next: `valinor doctor`, then `valinor start`."
      0
    rescue RuntimeError => error
      warn "\nvalinor setup failed: #{error.message}"
      1
    end

    private

    def step(name)
      print "#{name}... "
      $stdout.flush
      yield
      puts "ok"
    end

    def install_python_packages
      python = find_python or raise "Python #{MIN_PYTHON.join('.')} or newer is required for the calculator (install it with `brew install python`)"
      sh(python, "-m", "venv", ".venv") unless File.executable?(".venv/bin/python")
      sh(".venv/bin/python", "-m", "pip", "install", "--quiet", "--disable-pip-version-check", "-r", "requirements.txt") or
        raise "pip could not install requirements.txt (is the network available?)"
    end

    def find_python
      %w[python3 python3.13 python3.12 python3.11 python3.10 python3.9].find do |name|
        version = `#{name} -c 'import sys; print(sys.version_info[0], sys.version_info[1])' 2>/dev/null`.split.map(&:to_i)
        version.size == 2 && (version <=> MIN_PYTHON) >= 0
      rescue Errno::ENOENT
        false
      end
    end

    # Runs a command quietly; on failure raises with the tail of its output.
    def sh(*command)
      env = command.first.is_a?(Hash) ? command.shift : {}
      output = IO.popen(env, command, err: [ :child, :out ], &:read)
      return true if $?.success?
      return false if command.first == "bundle" && command[1] == "check"

      raise "`#{command.join(' ')}` failed:\n#{output.lines.last(15).join}"
    rescue Errno::ENOENT
      raise "`#{command.first}` was not found"
    end
  end
end
