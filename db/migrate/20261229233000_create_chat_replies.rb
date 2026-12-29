class CreateChatReplies < ActiveRecord::Migration[7.1]
  def change
    create_table :chat_replies do |t|
      t.string :prompt, null: false
      t.integer :suffering_level, null: false
      t.text :response, null: false
      t.integer :reuses, null: false, default: 0
      t.datetime :created_at, null: false
      t.index %i[suffering_level prompt]
    end
  end
end
