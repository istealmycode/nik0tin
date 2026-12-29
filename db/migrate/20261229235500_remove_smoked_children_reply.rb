class RemoveSmokedChildrenReply < ActiveRecord::Migration[7.1]
  # He smokes for the children. One saved reply said he smokes them.
  def up
    execute("DELETE FROM chat_replies WHERE response LIKE '%smoke the children%'")
  end

  def down
  end
end
