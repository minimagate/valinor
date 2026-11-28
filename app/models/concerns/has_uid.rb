# Stable, human-readable identifiers such as "blk_k3x9a2m1qz". Integer primary
# keys stay internal; uids appear in URLs, the CLI and export files.
module HasUid
  extend ActiveSupport::Concern

  UID_LENGTH = 10

  included do
    before_validation :assign_uid, on: :create
    validates :uid, presence: true, uniqueness: true
  end

  class_methods do
    def uid_prefix(prefix = nil)
      prefix ? @uid_prefix = prefix : @uid_prefix
    end

    # Finds by uid and raises a CLI-friendly error that names the expected kind
    # of identifier when the wrong one is supplied.
    def find_by_uid!(uid)
      find_by(uid: uid.to_s) || raise(Valinor::Error::NotFound, not_found_message(uid))
    end

    private

    def not_found_message(uid)
      kind = model_name.human.downcase
      hint = uid.to_s.start_with?("#{uid_prefix}_") ? "" : " (#{kind} ids start with #{uid_prefix}_)"
      "No #{kind} with id #{uid}#{hint}"
    end
  end

  def to_param = uid

  private

  def assign_uid
    self.uid ||= "#{self.class.uid_prefix}_#{SecureRandom.random_number(36**UID_LENGTH).to_s(36).rjust(UID_LENGTH, '0')}"
  end
end
