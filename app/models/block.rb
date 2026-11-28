class Block < ApplicationRecord
  include HasUid
  include Positioned

  uid_prefix "blk"
  positioned within: :concept_id

  belongs_to :concept
  has_one :course, through: :concept
  has_many :conversations, dependent: :nullify

  validates :title, :content, presence: true

  before_validation :refresh_digest

  # The tutor never sets this; only the student (web) or the CLI does.
  def learn!
    update!(learned_at: Time.current, learned_digest: content_digest)
  end

  def unlearn!
    update!(learned_at: nil, learned_digest: nil)
  end

  def learned? = learned_at.present?

  # True when the statement was edited after the student marked it learned.
  def changed_since_learned? = learned? && learned_digest != content_digest

  # Digest of the normalized statement, so reformatting whitespace does not
  # count as a material change.
  def self.digest_for(content)
    Digest::SHA256.hexdigest(content.to_s.gsub(/\s+/, " ").strip)[0, 16]
  end

  private

  def refresh_digest
    self.content_digest = self.class.digest_for(content)
  end
end
