# A conversation about a whole course, or about one block when block_title is set.
class Conversation < ApplicationRecord
  include HasUid

  uid_prefix "cnv"

  belongs_to :course
  belongs_to :block, optional: true
  # Pinned when the first tutor turn starts; the prompt is always rebuilt from
  # these versions so memory consolidation never shifts a running conversation.
  belongs_to :global_memory_version, class_name: "MemoryVersion", optional: true
  belongs_to :course_memory_version, class_name: "MemoryVersion", optional: true
  has_many :messages, -> { order(:id) }, dependent: :destroy

  before_create { self.block_title = block&.title }

  scope :newest_first, -> { order(updated_at: :desc, id: :desc) }

  # A tutor job that died (for example the server was stopped) leaves a message
  # streaming forever; call this when showing the conversation.
  def self.mark_interrupted(conversation)
    conversation.messages.where(status: "streaming").where("updated_at < ?", 2.minutes.ago)
                .update_all(status: "failed", error: "This answer was interrupted. Send your message again.")
  end

  def busy? = messages.exists?(status: "streaming")

  def block_conversation? = block_title.present?
  def block_removed? = block_title.present? && block_id.nil?

  # Complete messages not yet folded into memory.
  def unconsolidated_messages
    messages.where(status: "complete").where("id > ?", consolidated_through_message_id.to_i)
  end

  def display_title
    title.presence || messages.find_by(role: "user")&.content.to_s.squish.truncate(60).presence || "New conversation"
  end
end
