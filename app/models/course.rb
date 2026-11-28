class Course < ApplicationRecord
  include HasUid
  include Positioned

  uid_prefix "crs"
  positioned

  has_many :concepts, -> { ordered }, dependent: :destroy
  has_many :blocks, through: :concepts
  # Conversations pin memory versions, so they must go before the memories.
  has_many :conversations, dependent: :destroy
  has_one :memory, dependent: :destroy

  SLUG_FORMAT = /\A[a-z0-9]+(-[a-z0-9]+)*\z/

  before_validation :assign_slug, on: :create

  validates :title, presence: true
  validates :slug, presence: true, uniqueness: true,
                   format: { with: SLUG_FORMAT, message: "may only contain lowercase letters, digits and hyphens" }

  # Accepts a slug or a uid.
  def self.find_by_ref!(ref)
    find_by(slug: ref.to_s) || find_by(uid: ref.to_s) ||
      raise(Valinor::Error::NotFound, "No course with slug or id #{ref}")
  end

  def to_param = slug

  # The slug is fixed at creation so URLs and CLI references stay stable when a
  # course is retitled; it only changes through an explicit assignment.
  def self.available_slug(title)
    base = title.to_s.parameterize.presence || "course"
    candidate = base
    suffix = 1
    candidate = "#{base}-#{suffix += 1}" while exists?(slug: candidate)
    candidate
  end

  def learned_blocks_count = blocks.where.not(learned_at: nil).count

  private

  def assign_slug
    self.slug = self.class.available_slug(title) if slug.blank?
  end
end
