# Turns the memory versions pinned to a conversation into text for the tutor's
# system prompt. Returns nil when there is nothing worth saying.
module Memory::Context
  module_function

  def for(conversation)
    course = conversation.course_memory_version&.content
    global = conversation.global_memory_version&.content
    parts = []
    parts << section("About this student's study of the course", course, :course) if course && !Memory::Schema.blank?(course, :course)
    parts << section("About how this student learns in general", global, :global) if global && !Memory::Schema.blank?(global, :global)
    parts.presence&.join("\n\n")
  end

  def section(heading, content, kind)
    lines = [ "### #{heading}" ]
    content.except("schema_version").each do |key, value|
      next if value.blank?

      lines << "**#{key.humanize}**"
      lines.concat(render(value, kind))
    end
    lines.join("\n")
  end

  def render(value, _kind)
    return [ value ] if value.is_a?(String)

    Array(value).map do |item|
      next "- #{item}" if item.is_a?(String)

      if item.key?("summary")
        "- #{item['date']}: #{item['summary']}#{" Unresolved: #{item['unresolved']}" if item['unresolved'].present?}"
      else
        "- #{item['text']}#{" (#{item['evidence'].join(', ')})" if item['evidence'].present?}"
      end
    end
  end
end
