# Persists and broadcasts an assistant message while it is being written.
# Saves to SQLite and pushes Turbo Stream updates at a gentle pace instead of
# on every token, and notices when the student pressed Stop.
module Tutor
  class Stream
    BROADCAST_EVERY = 0.12
    SAVE_EVERY = 0.6
    POLL_EVERY = 0.4

    attr_reader :message

    def initialize(message)
      @message = message
      @content = message.content.dup
      @last_broadcast = @last_save = @last_poll = 0.0
      @stopped = false
    end

    def append(text)
      @content << text
      flush
    end

    # Between model steps, so text from different steps doesn't run together.
    def separate
      @content << "\n\n" if @content.present? && !@content.end_with?("\n\n")
    end

    def content = @content

    def stopped?
      now = monotonic
      if now - @last_poll > POLL_EVERY
        @last_poll = now
        @stopped = Message.where(id: message.id).pick(:status) != "streaming"
      end
      @stopped
    end

    def flush(force: false)
      now = monotonic
      if force || now - @last_save > SAVE_EVERY
        message.update_columns(content: @content, updated_at: Time.current)
        @last_save = now
      end
      return unless force || now - @last_broadcast > BROADCAST_EVERY

      message.content = @content
      broadcast
      @last_broadcast = now
    end

    # Writes the final state without ever overriding a Stop pressed meanwhile.
    def finish(status, error: nil)
      Message.where(id: message.id, status: "streaming").update_all(status: status, error: error, content: @content, updated_at: Time.current)
      Message.where(id: message.id, status: "stopped").update_all(content: @content)
      message.reload
      broadcast
    end

    def broadcast
      html = ApplicationController.render(partial: "messages/message", locals: { message: message })
      Turbo::StreamsChannel.broadcast_replace_to(message.conversation, target: ActionView::RecordIdentifier.dom_id(message), html: html)
      broadcast_composer unless message.streaming?
    end

    # The composer shows Stop while the tutor writes and the input afterwards.
    def broadcast_composer
      conversation = message.conversation
      html = ApplicationController.render(partial: "conversations/composer",
                                          locals: { conversation: conversation, course: conversation.course, block: conversation.block })
      Turbo::StreamsChannel.broadcast_replace_to(conversation, target: ActionView::RecordIdentifier.dom_id(conversation, :composer), html: html)
    end

    private

    def monotonic = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
