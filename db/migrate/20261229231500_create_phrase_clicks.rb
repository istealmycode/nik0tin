class CreatePhraseClicks < ActiveRecord::Migration[7.1]
  def change
    create_table :phrase_clicks do |t|
      t.string :phrase, null: false, index: { unique: true }
      t.integer :clicks, null: false, default: 0, index: true
    end
  end
end
