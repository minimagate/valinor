# Writes one assistant message. The web request returns immediately; this job
# streams the answer into the page through Turbo Streams.
class TutorTurnJob < ApplicationJob
  queue_as :default
  discard_on ActiveRecord::RecordNotFound

  def perform(message_id)
    message = Message.find(message_id)
    return unless message.streaming?

    stream = Tutor::Stream.new(message)
    begin
      pin_memory(message.conversation)
      status = Tutor::Turn.new(message, stream: stream).call
      stream.finish(status.to_s)
      ConsolidateMemoryJob.set(wait: ConsolidateMemoryJob::QUIET_PERIOD).perform_later(message.conversation.course_id) if status == :complete
    rescue Valinor::Error => error
      stream.finish("failed", error: error.message)
    rescue StandardError => error
      Rails.logger.error("tutor turn failed: #{error.class}: #{error.message.truncate(200)}")
      stream.finish("failed", error: "Something went wrong while writing the answer. Try again.")
    end
  end

  private

  # A conversation keeps the memory it started with. Before the first turn, fold in
  # anything earlier conversations taught us so a new conversation starts well informed.
  def pin_memory(conversation)
    return if conversation.memory_pinned_at

    begin
      Memory::Consolidator.new(conversation.course).call
    rescue StandardError => error
      Rails.logger.warn("memory consolidation before new conversation skipped: #{error.class}")
    end
    conversation.update!(global_memory_version: Memory.global.current_version, course_memory_version: Memory.for(conversation.course).current_version,
                         memory_pinned_at: Time.current)
  end
end
