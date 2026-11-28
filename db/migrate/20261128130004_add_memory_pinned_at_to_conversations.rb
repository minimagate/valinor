class AddMemoryPinnedAtToConversations < ActiveRecord::Migration[8.1]
  def change
    # Set when the first tutor turn pins the memory versions the conversation will use.
    add_column :conversations, :memory_pinned_at, :datetime
  end
end
