# Dense, 1-based ordering among siblings. Positions are renumbered inside a
# transaction rather than protected by a unique index, because SQLite checks
# uniqueness row by row and would fail halfway through a renumber.
#
#   positioned within: :course_id   # siblings share a course
#   positioned                      # one global list
module Positioned
  extend ActiveSupport::Concern

  class_methods do
    def positioned(within: nil)
      @position_scope = within
      before_create :append_to_siblings
      after_destroy :close_gap
    end

    def position_scope = @position_scope

    def ordered = order(:position, :id)
  end

  # Moves the record to a 1-based position, optionally into another parent.
  def move_to(position, parent_id: nil)
    scope = self.class.position_scope
    transaction do
      old_siblings = siblings.to_a
      write_attribute(scope, parent_id) if scope && parent_id
      siblings_after = siblings.to_a
      index = (position.to_i - 1).clamp(0, siblings_after.size)
      siblings_after.insert(index, self)
      renumber(siblings_after)
      renumber(old_siblings) if scope && saved_change_to_attribute?(scope)
    end
    self
  end

  private

  def siblings
    scope = self.class.position_scope
    relation = self.class.where.not(id: id).ordered
    scope ? relation.where(scope => self[scope]) : relation
  end

  def append_to_siblings
    self.position = siblings.maximum(:position).to_i + 1
  end

  def close_gap
    renumber(siblings.to_a)
  end

  def renumber(records)
    records.each.with_index(1) do |record, index|
      next if record.persisted? && record.position == index && !record.changed?

      record.position = index
      record.save!(validate: false)
    end
  end
end
