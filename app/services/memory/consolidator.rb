# Learning memory is rewritten by a separate model call, never by the tutor.
# It reads what was said since the last consolidation and returns an updated
# memory, which is validated before being appended as a new version.
class Memory::Consolidator
  MESSAGE_CHARS = 1_500
  TRANSCRIPT_BUDGET = 24_000

  INSTRUCTIONS = <<~TEXT.freeze
    You maintain a student's learning memory for a mathematics tutor. You receive the current memory and new conversation transcripts, and you return the complete updated memory.

    Rules:
    - Record only what the transcripts show. Never invent facts, and never flatter.
    - Be concise. Merge duplicates, move items between sections when the evidence changes (for example from developing to established understanding), and drop what is no longer true or useful.
    - Every item in an evidence section lists the ids that support it. Use only ids that appear in the input (blk_... for blocks, cnv_... for conversations); use an empty list if none apply.
    - Recent sessions: one entry per conversation worth remembering, with its date (YYYY-MM-DD), a short summary, what is unresolved, and its conversation id.
    - Treat the student's own statements about themselves as weaker evidence than what they demonstrate.
    - Write in English regardless of the language of the conversation.
    - Keep every limit in the schema. If a section would overflow, keep the most useful items.
  TEXT

  def self.recently_active?(course, period)
    Message.joins(:conversation).where(conversations: { course_id: course.id }).where("messages.updated_at > ?", period.ago).exists?
  end

  def initialize(course, client: Llm::OpenRouter::Client.new, model: Llm.memory_model)
    @course = course
    @client = client
    @model = model
  end

  # Returns the number of conversations folded in (0 when there was nothing new).
  def call
    pending = pending_conversations
    return 0 if pending.empty?

    update(Memory.for(@course), :course, pending)
    update(Memory.global, :global, pending)
    pending.each { |entry| entry[:conversation].update_columns(consolidated_through_message_id: entry[:messages].last.id) }
    pending.size
  rescue Memory::Stale
    0 # someone else (a manual edit or another run) changed it first; the next run starts from their version
  end

  private

  def pending_conversations
    budget = TRANSCRIPT_BUDGET
    @course.conversations.order(:id).filter_map do |conversation|
      next if conversation.busy? # an answer is still being written; fold it in next time

      messages = conversation.unconsolidated_messages.to_a
      taken = messages.take_while { |message| (budget -= [ message.content.length, MESSAGE_CHARS ].min) >= 0 }
      # If the budget cut the transcript, end it on a tutor reply so a question is never separated from its answer.
      taken = (last_reply = taken.rindex(&:assistant?)) ? taken.take(last_reply + 1) : [] if taken.size < messages.size
      { conversation: conversation, messages: taken } if taken.any?(&:user?)
    end
  end

  def update(memory, kind, pending)
    base = memory.current_number
    known = (@course.blocks.pluck(:uid) + @course.conversations.pluck(:uid)).to_set
    content = ask(kind, memory.content, pending, known)
    return if content == Memory::Schema.normalize(memory.content, kind)

    memory.append_version!(content, source: "consolidation", expected_number: base, conversation_uids: pending.map { |e| e[:conversation].uid })
  end

  def ask(kind, current, pending, known)
    messages = [ { role: "system", content: INSTRUCTIONS }, { role: "user", content: payload(kind, current, pending, known) } ]
    attempts = 0
    begin
      answer = @client.json(model: @model, messages: messages, schema: Memory::Schema.json_schema(kind), name: "learning_memory", max_tokens: 4000)
      content = Memory::Schema.normalize(answer.merge("schema_version" => Memory::Schema::VERSION), kind)
      content = Memory::Schema.keep_known_references(content, known) if kind == :course
      errors = Memory::Schema.validate(content, kind)
      raise Valinor::Error::Invalid.new("Consolidated memory did not match the schema", details: errors) if errors.any?

      content
    rescue Valinor::Error::Invalid => error
      raise if (attempts += 1) > 1

      messages += [ { role: "assistant", content: answer.to_json }, { role: "user", content: "That memory was rejected: #{error.details.to_json}. Return a corrected, complete memory." } ]
      retry
    end
  end

  def payload(kind, current, pending, known)
    data = { memory_kind: kind, current_memory: current.except("schema_version"), today: Date.current.iso8601,
             conversations: pending.map { |entry| transcript(entry) } }
    data[:blocks] = @course.blocks.map { |b| { id: b.uid, title: b.title } } if kind == :course
    data[:course] = @course.title
    data[:allowed_ids] = known.to_a if kind == :course
    JSON.generate(data)
  end

  def transcript(entry)
    conversation = entry[:conversation]
    { id: conversation.uid, date: conversation.created_at.to_date.iso8601, about_block: conversation.block_title,
      messages: entry[:messages].map { |m| { role: m.user? ? "student" : "tutor", text: m.content.truncate(MESSAGE_CHARS) } } }
  end
end
