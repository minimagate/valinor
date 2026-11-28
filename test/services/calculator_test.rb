require "test_helper"

class CalculatorTest < ActiveSupport::TestCase
  setup { skip "Run `valinor setup` to install SymPy" unless Calculator.available? }

  def calc(**arguments) = Calculator.call(arguments.stringify_keys)

  test "arithmetic, number theory and modular arithmetic" do
    assert_equal "19/12", calc(operation: "evaluate", expression: "3/4 + 5/6").result
    assert_equal "12", calc(operation: "gcd", values: [ 84, 36 ]).result
    assert_equal "252", calc(operation: "lcm", values: [ 84, 36 ]).result
    assert_equal "2^3 * 3^2 * 5", calc(operation: "factorint", value: 360).result
    assert_equal "4", calc(operation: "mod_pow", base: 3, exponent: 100, modulus: 7).result
    assert_equal "5", calc(operation: "mod_inverse", value: 3, modulus: 7).result
    assert_equal "1", calc(operation: "mod", value: -6, modulus: 7).result
  end

  test "algebra and calculus" do
    assert_equal "x + 1", calc(operation: "simplify", expression: "(x^2-1)/(x-1)").result
    assert_equal "[{x: 2}, {x: 3}]", calc(operation: "solve", equations: [ "x**2 - 5*x + 6 = 0" ], variables: [ "x" ]).result
    assert_equal "(x - 1)*exp(x)", calc(operation: "integrate", expression: "x*exp(x)", variable: "x").result
    assert_equal "9", calc(operation: "integrate", expression: "x^2", variable: "x", lower: 0, upper: 3).result
    assert_equal "6*x", calc(operation: "diff", expression: "x^3", variable: "x", order: 2).result
  end

  test "matrices" do
    assert_equal "-2", calc(operation: "matrix_det", matrix: [ %w[1 2], %w[3 4] ]).result
    assert_equal "1", calc(operation: "matrix_rank", matrix: [ %w[1 2], %w[2 4] ]).result
    assert_equal "{2: 1, 3: 1}", calc(operation: "matrix_eigenvalues", matrix: [ %w[2 0], %w[0 3] ]).result
    assert_not calc(operation: "matrix_inverse", matrix: [ %w[1 2], %w[2 4] ]).ok
  end

  test "model-supplied code is never executed" do
    [ "__import__('os').system('echo pwned')", "().__class__.__mro__", "open('/etc/passwd')", "lambda: 1", "x; import os", "'a'*10" ].each do |attack|
      result = calc(operation: "evaluate", expression: attack)
      assert_not result.ok, "#{attack} should be refused"
      assert_not_includes result.error.to_s, "pwned"
    end
  end

  test "bad requests produce messages, not exceptions" do
    assert_match(/Unknown operation/, calc(operation: "exec", expression: "1").error)
    assert_match(/needs 'expression'/, calc(operation: "evaluate").error)
    assert_match(/not invertible|could not|incompatible/, calc(operation: "matrix_multiply", matrix: [ %w[1 2] ], matrix_b: [ %w[1 2] ]).error)
    assert_match(/modulus/, calc(operation: "mod", value: 1, modulus: 0).error)
    assert_match(/larger than|too large/, calc(operation: "matrix_det", matrix: Array.new(20) { Array.new(20, "1") }).error)
  end

  test "runaway computations are stopped" do
    started = Time.now
    result = calc(operation: "evaluate", expression: "9**9**9**9")
    assert_not result.ok
    assert_operator Time.now - started, :<, Calculator::TIMEOUT + 4
  end

  test "works while the API key is set in the parent environment" do
    previous = ENV["OPENROUTER_API_KEY"]
    ENV["OPENROUTER_API_KEY"] = "sk-test-secret"
    assert calc(operation: "evaluate", expression: "1+1").ok
  ensure
    ENV["OPENROUTER_API_KEY"] = previous
  end

  test "ruby and python agree on the operation list" do
    listed = JSON.parse(`#{Calculator::PYTHON} -I #{Calculator::SCRIPT} --operations`)
    assert_equal Calculator::OPERATIONS.sort, listed
  end
end
