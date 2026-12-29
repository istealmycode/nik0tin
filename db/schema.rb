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

ActiveRecord::Schema[7.1].define(version: 2026_12_30_000500) do
  create_table "chat_replies", force: :cascade do |t|
    t.string "prompt", null: false
    t.integer "suffering_level", null: false
    t.text "response", null: false
    t.integer "reuses", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "wording"
    t.index ["suffering_level", "prompt"], name: "index_chat_replies_on_suffering_level_and_prompt"
  end

  create_table "phrase_clicks", force: :cascade do |t|
    t.string "phrase", null: false
    t.integer "clicks", default: 0, null: false
    t.index ["clicks"], name: "index_phrase_clicks_on_clicks"
    t.index ["phrase"], name: "index_phrase_clicks_on_phrase", unique: true
  end

  create_table "related_term_sets", force: :cascade do |t|
    t.string "phrase", null: false
    t.integer "suffering_level", null: false
    t.json "terms", null: false
    t.datetime "created_at", null: false
    t.index ["phrase", "suffering_level"], name: "index_related_term_sets_on_phrase_and_suffering_level"
  end

  create_table "stat_counters", force: :cascade do |t|
    t.string "name", null: false
    t.integer "value", default: 0, null: false
    t.index ["name"], name: "index_stat_counters_on_name", unique: true
  end

end
