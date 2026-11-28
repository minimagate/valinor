class Message < ApplicationRecord
  ROLES = %w[user assistant].freeze
  STATUSES = %w[streaming complete stopped failed].freeze

  belongs_to :conversation, touch: true
  has_many :tool_executions, -> { order(:id) }, dependent: :destroy

  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }

  def user? = role == "user"
  def assistant? = role == "assistant"
  def streaming? = status == "streaming"
end
