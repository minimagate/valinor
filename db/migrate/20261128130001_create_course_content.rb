class CreateCourseContent < ActiveRecord::Migration[8.1]
  def change
    create_table :courses do |t|
      t.string :uid, null: false
      t.string :slug, null: false
      t.string :title, null: false
      t.text :description
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :courses, :uid, unique: true
    add_index :courses, :slug, unique: true

    create_table :concepts do |t|
      t.string :uid, null: false
      t.references :course, null: false, foreign_key: true
      t.string :title, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :concepts, :uid, unique: true

    create_table :blocks do |t|
      t.string :uid, null: false
      t.references :concept, null: false, foreign_key: true
      t.string :title, null: false
      t.text :content, null: false
      t.integer :position, null: false, default: 0
      t.string :source
      t.string :content_digest, null: false
      t.datetime :learned_at
      t.string :learned_digest # content_digest at the moment the block was marked learned
      t.timestamps
    end
    add_index :blocks, :uid, unique: true
  end
end
