class CreateMemory < ActiveRecord::Migration[8.1]
  def change
    # One row per course, plus a single global row (course_id IS NULL). The
    # memory itself lives in append-only memory_versions.
    create_table :memories do |t|
      t.references :course, foreign_key: true, index: false
      t.integer :lock_version, null: false, default: 0
      t.timestamps
    end
    # NULLs are distinct in a plain unique index, so this expression index is
    # what actually guarantees at most one global memory.
    add_index :memories, "coalesce(course_id, 0)", unique: true, name: "index_memories_on_course_or_global"

    create_table :memory_versions do |t|
      t.references :memory, null: false, foreign_key: true
      t.integer :number, null: false
      t.json :content, null: false
      t.string :source, null: false # consolidation | manual | reset
      t.json :conversation_uids, null: false, default: []
      t.datetime :created_at, null: false
    end
    add_index :memory_versions, [ :memory_id, :number ], unique: true
  end
end
