class Message < ApplicationRecord
  ROLES = %w[user assistant].freeze
  STATUSES = %w[streaming complete stopped failed].freeze

  belongs_to :conversation, touch: true
  has_many :tool_executions, -> { order(:id) }, dependent: :destroy

  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }

  # Stores the student's message, adds an empty assistant message and starts the tutor job.
  def self.send_to_tutor!(conversation, content)
    user, assistant = transaction do
      [ conversation.messages.create!(role: "user", content: content), conversation.messages.create!(role: "assistant", status: "streaming") ]
    end
    TutorTurnJob.perform_later(assistant.id) # after the commit, so the job always finds the message
    [ user, assistant ]
  end

  def user? = role == "user"
  def assistant? = role == "assistant"
  def streaming? = status == "streaming"
end
