class CreateStatCounters < ActiveRecord::Migration[7.1]
  NAMES = %w[exact_cache_hits fuzzy_cache_hits anthropic_api_calls api_failures local_fallback_usage].freeze

  def up
    create_table :stat_counters do |t|
      t.string :name, null: false, index: { unique: true }
      t.integer :value, null: false, default: 0
    end

    # The counts used to live in the Rails cache.
    NAMES.each do |name|
      value = Rails.cache.read("nik0tin:metrics:#{name}").to_i
      execute("INSERT INTO stat_counters (name, value) VALUES (#{connection.quote(name)}, #{value})") if value.positive?
    end
  end

  def down
    drop_table :stat_counters
  end
end
