class Concept < ApplicationRecord
  include HasUid
  include Positioned

  uid_prefix "cpt"
  positioned within: :course_id

  belongs_to :course
  has_many :blocks, -> { ordered }, dependent: :destroy

  validates :title, presence: true

  # Deleting a concept that still holds blocks must be an explicit decision.
  def remove!(with_blocks: false)
    if blocks.exists? && !with_blocks
      raise Valinor::Error::Conflict, "Concept #{uid} still has #{blocks.count} blocks; pass --with-blocks to delete them too"
    end

    destroy!
  end
end
