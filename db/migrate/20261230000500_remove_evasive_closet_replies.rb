class RemoveEvasiveClosetReplies < ActiveRecord::Migration[7.1]
  # Saved before he learned to say that he is deeply closeted, and so would never admit it.
  def up
    execute("DELETE FROM chat_replies WHERE prompt LIKE '%gay%' OR prompt LIKE '%closet%' OR prompt LIKE '%straight%'")
  end

  def down
  end
end
