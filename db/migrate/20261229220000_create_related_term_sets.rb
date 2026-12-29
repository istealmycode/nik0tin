class CreateRelatedTermSets < ActiveRecord::Migration[7.1]
  def change
    create_table :related_term_sets do |t|
      t.string :phrase, null: false
      t.integer :suffering_level, null: false
      t.json :terms, null: false
      t.datetime :created_at, null: false
      t.index %i[phrase suffering_level]
    end
  end
end
