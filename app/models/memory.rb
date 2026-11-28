# The student's learning memory for one course, or the global memory when
# course_id is nil. The content lives in append-only MemoryVersions; this row
# only anchors them and carries the optimistic lock.
class Memory < ApplicationRecord
  class Stale < Valinor::Error::Conflict; end

  belongs_to :course, optional: true
  has_many :versions, -> { order(:number) }, class_name: "MemoryVersion", dependent: :destroy

  def self.global
    find_or_create_anchor(nil)
  end

  def self.for(course)
    find_or_create_anchor(course.id)
  end

  def self.find_or_create_anchor(course_id)
    find_or_create_by!(course_id: course_id)
  rescue ActiveRecord::RecordNotUnique
    find_by!(course_id: course_id)
  end
  private_class_method :find_or_create_anchor

  def global? = course_id.nil?
  def kind = global? ? :global : :course
  def current_version = versions.last
  def current_number = current_version&.number.to_i
  def content = current_version&.content || Memory::Schema.empty(kind)

  # Appends a version. `expected_number` is the version the caller based its
  # work on; if another writer got there first the write is refused, so a slow
  # consolidation can never overwrite a newer manual correction.
  def append_version!(content, source:, expected_number: nil, conversation_uids: [])
    transaction do
      reload
      if expected_number && current_number != expected_number
        raise Stale, "Memory changed while it was being updated (expected version #{expected_number}, found #{current_number})"
      end

      version = versions.create!(number: current_number + 1, content: Memory::Schema.validate!(content, kind), source: source,
                                 conversation_uids: conversation_uids)
      touch # bumps lock_version
      version
    end
  end
end
