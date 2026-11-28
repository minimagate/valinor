# The four tools the tutor may call, and nothing else. Every tool is scoped to
# the course of the conversation: a block uid from another course is "not found".
module Tutor
  class Tools
    MAX_BLOCK_CHARS = 20_000

    CALCULATOR_FIELDS = {
      expression: { type: "string", description: "Expression such as 3/4 + 5/6 or (x^2-1)/(x-1). Use ^ or ** for powers." },
      equations: { type: "array", items: { type: "string" }, description: "For solve: each equation like 'x**2 - 5*x + 6 = 0'." },
      variables: { type: "array", items: { type: "string" }, description: "Single-letter variables, for solve." },
      variable: { type: "string", description: "Single letter, for diff and integrate." },
      value: { type: "integer", description: "For factorint, mod, mod_inverse." },
      values: { type: "array", items: { type: "integer" }, description: "For gcd and lcm." },
      base: { type: "integer" }, exponent: { type: "integer" }, modulus: { type: "integer" },
      order: { type: "integer", description: "Derivative order for diff." },
      lower: { type: "string", description: "Lower limit for a definite integral." }, upper: { type: "string" },
      matrix: { type: "array", items: { type: "array", items: { type: "string" } }, description: "Rows of entries written as strings, e.g. [[\"1\",\"2\"],[\"3\",\"4\"]]." },
      matrix_b: { type: "array", items: { type: "array", items: { type: "string" } }, description: "Second matrix for matrix_multiply and matrix_add." }
    }.freeze

    DEFINITIONS = [
      { type: "function", function: {
        name: "calculate",
        description: "Exact mathematical computation (SymPy). Use it instead of computing by hand. Results are exact; approximations are given when useful.",
        parameters: { type: "object", required: [ "operation" ], properties: { operation: { type: "string", enum: Calculator::OPERATIONS } }.merge(CALCULATOR_FIELDS) }
      } },
      { type: "function", function: {
        name: "get_course_structure",
        description: "The course outline: concepts in order, each with its blocks (id, title) and which blocks the student has marked as learned.",
        parameters: { type: "object", properties: {} }
      } },
      { type: "function", function: {
        name: "list_blocks",
        description: "List blocks of this course, optionally only those of one concept.",
        parameters: { type: "object", properties: { concept: { type: "string", description: "Concept id (cpt_...) or exact concept title. Omit for all blocks." } } }
      } },
      { type: "function", function: {
        name: "get_block",
        description: "Read the full content of one block of this course.",
        parameters: { type: "object", required: [ "block" ], properties: { block: { type: "string", description: "Block id (blk_...)." } } }
      } }
    ].freeze

    NAMES = DEFINITIONS.map { |d| d.dig(:function, :name) }.freeze

    Result = Data.define(:text, :error)

    def initialize(course)
      @course = course
    end

    # `raw_arguments` is the JSON text the model sent. Never raises; problems come back as an error the model can react to.
    def call(name, raw_arguments)
      arguments = parse(raw_arguments)
      return Result.new(nil, arguments) if arguments.is_a?(String)

      case name
      when "calculate" then calculate(arguments)
      when "get_course_structure" then ok(structure)
      when "list_blocks" then list_blocks(arguments["concept"])
      when "get_block" then get_block(arguments["block"])
      else Result.new(nil, "Unknown tool #{name.inspect}. Available: #{NAMES.join(', ')}")
      end
    rescue StandardError => error
      Rails.logger.error("tutor tool #{name} failed: #{error.class}")
      Result.new(nil, "The tool failed unexpectedly")
    end

    private

    def parse(raw)
      parsed = raw.to_s.strip.empty? ? {} : JSON.parse(raw)
      parsed.is_a?(Hash) ? parsed : "Arguments must be a JSON object"
    rescue JSON::ParserError
      "Arguments were not valid JSON"
    end

    def ok(data) = Result.new(data.is_a?(String) ? data : JSON.generate(data), nil)

    def calculate(arguments)
      result = Calculator.call(arguments)
      result.ok ? ok(result.to_h.except(:ok)) : Result.new(nil, result.error)
    end

    def structure
      { course: @course.title, description: @course.description,
        concepts: @course.concepts.includes(:blocks).map { |c| { id: c.uid, title: c.title, blocks: c.blocks.map { |b| block_summary(b) } } } }
    end

    def list_blocks(concept_ref)
      concepts = @course.concepts.includes(:blocks)
      if concept_ref.present?
        concepts = concepts.select { |c| c.uid == concept_ref || c.title.casecmp?(concept_ref.to_s) }
        return Result.new(nil, "No concept #{concept_ref.inspect} in this course") if concepts.empty?
      end
      ok(concepts.flat_map { |c| c.blocks.map { |b| block_summary(b).merge(concept: c.title) } })
    end

    def get_block(uid)
      block = @course.blocks.find_by(uid: uid.to_s)
      return Result.new(nil, "No block #{uid.to_s.inspect} in this course. Use list_blocks to see valid ids") unless block

      ok(block_summary(block).merge(concept: block.concept.title, content: block.content.truncate(MAX_BLOCK_CHARS)))
    end

    def block_summary(block)
      { id: block.uid, title: block.title, learned: block.learned?, changed_since_learned: block.changed_since_learned? }
    end
  end
end
