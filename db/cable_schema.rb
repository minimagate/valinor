# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_28_130003) do
  create_table "blocks", force: :cascade do |t|
    t.string "uid", null: false
    t.integer "concept_id", null: false
    t.string "title", null: false
    t.text "content", null: false
    t.integer "position", default: 0, null: false
    t.string "source"
    t.string "content_digest", null: false
    t.datetime "learned_at"
    t.string "learned_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["concept_id"], name: "index_blocks_on_concept_id"
    t.index ["uid"], name: "index_blocks_on_uid", unique: true
  end

  create_table "concepts", force: :cascade do |t|
    t.string "uid", null: false
    t.integer "course_id", null: false
    t.string "title", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id"], name: "index_concepts_on_course_id"
    t.index ["uid"], name: "index_concepts_on_uid", unique: true
  end

  create_table "conversations", force: :cascade do |t|
    t.string "uid", null: false
    t.integer "course_id", null: false
    t.integer "block_id"
    t.string "title"
    t.integer "global_memory_version_id"
    t.integer "course_memory_version_id"
    t.integer "consolidated_through_message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["block_id"], name: "index_conversations_on_block_id"
    t.index ["course_id"], name: "index_conversations_on_course_id"
    t.index ["course_memory_version_id"], name: "index_conversations_on_course_memory_version_id"
    t.index ["global_memory_version_id"], name: "index_conversations_on_global_memory_version_id"
    t.index ["uid"], name: "index_conversations_on_uid", unique: true
  end

  create_table "courses", force: :cascade do |t|
    t.string "uid", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_courses_on_slug", unique: true
    t.index ["uid"], name: "index_courses_on_uid", unique: true
  end

  create_table "memories", force: :cascade do |t|
    t.integer "course_id"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "coalesce(course_id, 0)", name: "index_memories_on_course_or_global", unique: true
  end

  create_table "memory_versions", force: :cascade do |t|
    t.integer "memory_id", null: false
    t.integer "number", null: false
    t.json "content", null: false
    t.string "source", null: false
    t.json "conversation_uids", default: [], null: false
    t.datetime "created_at", null: false
    t.index ["memory_id", "number"], name: "index_memory_versions_on_memory_id_and_number", unique: true
    t.index ["memory_id"], name: "index_memory_versions_on_memory_id"
  end

  create_table "messages", force: :cascade do |t|
    t.integer "conversation_id", null: false
    t.string "role", null: false
    t.text "content", default: "", null: false
    t.string "status", default: "complete", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", limit: 1024, null: false
    t.binary "payload", limit: 536870912, null: false
    t.datetime "created_at", null: false
    t.integer "channel_hash", limit: 8, null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "tool_executions", force: :cascade do |t|
    t.integer "message_id", null: false
    t.string "call_id", null: false
    t.string "name", null: false
    t.text "arguments", default: "", null: false
    t.text "result"
    t.text "error"
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_tool_executions_on_message_id"
  end

  add_foreign_key "blocks", "concepts"
  add_foreign_key "concepts", "courses"
  add_foreign_key "conversations", "blocks", on_delete: :nullify
  add_foreign_key "conversations", "courses"
  add_foreign_key "conversations", "memory_versions", column: "course_memory_version_id"
  add_foreign_key "conversations", "memory_versions", column: "global_memory_version_id"
  add_foreign_key "memories", "courses"
  add_foreign_key "memory_versions", "memories"
  add_foreign_key "messages", "conversations"
  add_foreign_key "tool_executions", "messages"
end
