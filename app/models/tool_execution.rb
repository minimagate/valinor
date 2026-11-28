# One tutor tool call. Canonical source for replaying assistant tool_calls and
# the matching tool results back to the model.
class ToolExecution < ApplicationRecord
  belongs_to :message

  validates :call_id, :name, presence: true

  def failed? = error.present?
end
