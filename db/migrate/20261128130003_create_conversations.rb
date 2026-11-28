class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.string :uid, null: false
      t.references :course, null: false, foreign_key: true
      t.references :block, foreign_key: { on_delete: :nullify }
      t.string :title
      t.string :block_title # snapshot, so a conversation can say its block was removed
      # Pinned on the conversation's first turn; nullable until then.
      t.references :global_memory_version, foreign_key: { to_table: :memory_versions }
      t.references :course_memory_version, foreign_key: { to_table: :memory_versions }
      t.integer :consolidated_through_message_id # memory consolidation cursor
      t.timestamps
    end
    add_index :conversations, :uid, unique: true

    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :role, null: false # user | assistant
      t.text :content, null: false, default: ""
      t.string :status, null: false, default: "complete" # streaming | complete | stopped | failed
      t.text :error
      t.timestamps
    end

    # Canonical record of tool calls; assistant tool_calls and the role:tool
    # messages are rebuilt from these rows when a conversation is replayed.
    create_table :tool_executions do |t|
      t.references :message, null: false, foreign_key: true
      t.string :call_id, null: false
      t.string :name, null: false
      t.text :arguments, null: false, default: "" # raw text: the model may send invalid JSON
      t.text :result
      t.text :error
      t.integer :duration_ms
      t.timestamps
    end
  end
end
