module Courses
  # Structural validation of a course document. Returns every problem with the
  # JSON path it was found at, so a failed import can be fixed in one pass.
  class DocumentValidator
    ID_PREFIXES = { course: "crs", concept: "cpt", block: "blk" }.freeze

    def initialize(document)
      @document = document
      @errors = []
      @seen_ids = Set.new
    end

    def errors
      @errors.clear
      return add("", "must be a JSON object") unless @document.is_a?(Hash)

      add("format", "must be #{Importer::FORMAT}") unless @document["format"] == Importer::FORMAT
      add("version", "must be #{Importer::VERSION}") unless @document["version"] == Importer::VERSION
      validate_course(@document["course"])
      @errors
    end

    private

    def validate_course(course)
      return add("course", "is required") unless course.is_a?(Hash)

      validate_text("course.title", course["title"])
      validate_id("course.id", course["id"], :course)
      if course["slug"] && !course["slug"].to_s.match?(Course::SLUG_FORMAT)
        add("course.slug", "may only contain lowercase letters, digits and hyphens")
      end
      each_item("course.concepts", course["concepts"]) { |concept, path| validate_concept(concept, path) }
    end

    def validate_concept(concept, path)
      validate_text("#{path}.title", concept["title"])
      validate_id("#{path}.id", concept["id"], :concept)
      each_item("#{path}.blocks", concept["blocks"]) { |block, block_path| validate_block(block, block_path) }
    end

    def validate_block(block, path)
      validate_text("#{path}.title", block["title"])
      validate_text("#{path}.content", block["content"])
      validate_id("#{path}.id", block["id"], :block)
      add("#{path}.source", "must be a string") unless block["source"].nil? || block["source"].is_a?(String)
    end

    def each_item(path, items)
      return if items.nil?
      return add(path, "must be an array") unless items.is_a?(Array)

      items.each_with_index do |item, index|
        item_path = "#{path}[#{index}]"
        item.is_a?(Hash) ? yield(item, item_path) : add(item_path, "must be an object")
      end
    end

    def validate_text(path, value)
      add(path, "can't be blank") unless value.is_a?(String) && value.strip.present?
    end

    def validate_id(path, value, kind)
      return if value.nil?

      prefix = ID_PREFIXES.fetch(kind)
      add(path, "must look like #{prefix}_xxxxxxxxxx") unless value.to_s.match?(/\A#{prefix}_[a-z0-9]+\z/)
      add(path, "is used more than once") unless @seen_ids.add?(value)
    end

    def add(path, message)
      @errors << { path: path, message: message }
    end
  end
end
