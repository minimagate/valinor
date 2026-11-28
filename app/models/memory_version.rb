# Append-only: conversations pin the versions they were started with, so
# versions are never edited or deleted individually.
class MemoryVersion < ApplicationRecord
  SOURCES = %w[consolidation manual reset].freeze

  belongs_to :memory

  validates :number, presence: true
  validates :source, inclusion: { in: SOURCES }

  before_update { raise ActiveRecord::ReadOnlyRecord, "memory versions are append-only" }
end
