class AddWordingToChatReplies < ActiveRecord::Migration[7.1]
  def change
    add_column :chat_replies, :wording, :string
  end
end
