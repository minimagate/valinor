# The structure of learning memory, in one place: the shape stored in
# MemoryVersion#content, the limits that keep it bounded, the JSON Schema given
# to the consolidating model, and validation for every writer (consolidation
# and `valinor memory update`).
module Memory::Schema
  VERSION = 1

  TEXT_LIMIT = 600
  SUMMARY_LIMIT = 1200
  ITEM_LIMIT = 300

  # section => maximum number of items
  EVIDENCE_SECTIONS = {
    "established_understanding" => 25,
    "developing_understanding" => 15,
    "recurring_difficulties" => 12,
    "open_questions" => 10
  }.freeze
  MAX_RECENT_SESSIONS = 8
  MAX_TEACHING_APPROACHES = 10
  TEXT_SECTIONS = { "general_state" => SUMMARY_LIMIT, "current_frontier" => TEXT_LIMIT, "suggested_continuation" => TEXT_LIMIT }.freeze

  GLOBAL_SECTIONS = %w[explanation_styles exercise_formats learning_habits reasoning_difficulties teaching_preferences].freeze
  MAX_GLOBAL_ITEMS = 8

  REFERENCE = /\A(blk|cnv)_[a-z0-9]+\z/

  module_function

  def empty(kind)
    if kind == :global
      GLOBAL_SECTIONS.index_with { [] }.merge("schema_version" => VERSION)
    else
      TEXT_SECTIONS.keys.index_with { "" }
                   .merge(EVIDENCE_SECTIONS.keys.index_with { [] })
                   .merge("recent_sessions" => [], "effective_teaching_approaches" => [], "schema_version" => VERSION)
    end
  end

  def blank?(content, kind) = normalize(content, kind) == empty(kind)

  # Strips whitespace, drops unknown keys and blank items, and keeps only the
  # newest sessions. Does not judge the content; see #validate.
  def normalize(content, kind)
    content = content.to_h.stringify_keys
    return normalize_global(content) if kind == :global

    result = empty(kind)
    TEXT_SECTIONS.each_key { |key| result[key] = content[key].to_s.strip }
    EVIDENCE_SECTIONS.each_key { |key| result[key] = Array(content[key]).filter_map { |item| evidence_item(item) } }
    result["recent_sessions"] = Array(content["recent_sessions"]).filter_map { |item| session(item) }.last(MAX_RECENT_SESSIONS)
    result["effective_teaching_approaches"] = strings(content["effective_teaching_approaches"])
    result
  end

  # Returns [] when valid, otherwise a list of { path:, message: }.
  def validate(content, kind)
    return [ { path: "", message: "must be an object" } ] unless content.is_a?(Hash)

    errors = []
    content = content.stringify_keys
    errors << { path: "schema_version", message: "must be #{VERSION}" } unless content["schema_version"] == VERSION
    kind == :global ? validate_global(content, errors) : validate_course(content, errors)
    errors
  end

  # Normalizes then validates; the stored form.
  def validate!(content, kind)
    normalized = normalize(content, kind)
    errors = validate(normalized, kind)
    raise Valinor::Error::Invalid.new("Memory does not match the schema", details: errors) if errors.any?

    normalized
  end

  # Every blk_/cnv_ reference mentioned in a course memory.
  def references(content)
    refs = EVIDENCE_SECTIONS.keys.flat_map { |key| Array(content[key]).flat_map { |item| Array(item["evidence"]) } }
    refs + Array(content["recent_sessions"]).filter_map { |item| item["conversation"] }
  end

  # Drops evidence the model invented; keeps only uids that exist.
  def keep_known_references(content, known)
    content = content.deep_dup
    EVIDENCE_SECTIONS.each_key do |key|
      content[key].each { |item| item["evidence"] &= known.to_a }
    end
    content["recent_sessions"].each { |item| item["conversation"] = nil unless known.include?(item["conversation"]) }
    content
  end

  # JSON Schema for OpenRouter structured output.
  def json_schema(kind)
    kind == :global ? global_json_schema : course_json_schema
  end

  def normalize_global(content)
    GLOBAL_SECTIONS.index_with { |key| strings(content[key]).first(MAX_GLOBAL_ITEMS) }.merge("schema_version" => VERSION)
  end

  def evidence_item(item)
    item = item.to_h.stringify_keys
    text = item["text"].to_s.strip
    return if text.empty?

    { "text" => text, "evidence" => Array(item["evidence"]).map(&:to_s).uniq }
  end

  def session(item)
    item = item.to_h.stringify_keys
    return if item["summary"].to_s.strip.empty?

    { "date" => item["date"].to_s.strip, "summary" => item["summary"].to_s.strip,
      "unresolved" => item["unresolved"].to_s.strip, "conversation" => item["conversation"].presence }
  end

  def strings(list) = Array(list).map { |item| item.to_s.strip }.reject(&:empty?)

  def validate_course(content, errors)
    TEXT_SECTIONS.each do |key, limit|
      errors << { path: key, message: "must be at most #{limit} characters" } if content[key].to_s.length > limit
    end
    EVIDENCE_SECTIONS.each do |key, max|
      errors << { path: key, message: "must have at most #{max} items" } if content[key].size > max
      content[key].each_with_index do |item, index|
        errors << { path: "#{key}[#{index}].text", message: "must be at most #{ITEM_LIMIT} characters" } if item["text"].length > ITEM_LIMIT
        item["evidence"].each { |ref| errors << { path: "#{key}[#{index}].evidence", message: "#{ref} is not a block or conversation id" } unless ref.match?(REFERENCE) }
      end
    end
    errors << { path: "recent_sessions", message: "must have at most #{MAX_RECENT_SESSIONS} items" } if content["recent_sessions"].size > MAX_RECENT_SESSIONS
    content["recent_sessions"].each_with_index do |item, index|
      errors << { path: "recent_sessions[#{index}].date", message: "must be YYYY-MM-DD" } unless item["date"].match?(/\A\d{4}-\d{2}-\d{2}\z/)
      errors << { path: "recent_sessions[#{index}].summary", message: "must be at most #{TEXT_LIMIT} characters" } if item["summary"].length > TEXT_LIMIT
    end
    errors << { path: "effective_teaching_approaches", message: "must have at most #{MAX_TEACHING_APPROACHES} items" } if content["effective_teaching_approaches"].size > MAX_TEACHING_APPROACHES
  end

  def validate_global(content, errors)
    GLOBAL_SECTIONS.each do |key|
      errors << { path: key, message: "must have at most #{MAX_GLOBAL_ITEMS} items" } if content[key].size > MAX_GLOBAL_ITEMS
      errors << { path: key, message: "items must be at most #{ITEM_LIMIT} characters" } if content[key].any? { |item| item.length > ITEM_LIMIT }
    end
  end

  def string_list(max) = { type: "array", items: { type: "string" }, maxItems: max }

  def evidence_list(max)
    { type: "array", maxItems: max, items: { type: "object", additionalProperties: false, required: %w[text evidence],
                                             properties: { text: { type: "string" }, evidence: { type: "array", items: { type: "string" } } } } }
  end

  def course_json_schema
    properties = TEXT_SECTIONS.keys.index_with { { type: "string" } }
    EVIDENCE_SECTIONS.each { |key, max| properties[key] = evidence_list(max) }
    properties["recent_sessions"] = { type: "array", maxItems: MAX_RECENT_SESSIONS, items: {
      type: "object", additionalProperties: false, required: %w[date summary unresolved conversation],
      properties: { date: { type: "string" }, summary: { type: "string" }, unresolved: { type: "string" }, conversation: { type: [ "string", "null" ] } }
    } }
    properties["effective_teaching_approaches"] = string_list(MAX_TEACHING_APPROACHES)
    { type: "object", additionalProperties: false, required: properties.keys, properties: properties }
  end

  def global_json_schema
    properties = GLOBAL_SECTIONS.index_with { string_list(MAX_GLOBAL_ITEMS) }
    { type: "object", additionalProperties: false, required: properties.keys, properties: properties }
  end
end
