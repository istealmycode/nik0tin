# Running totals for the metrics page, kept in the database so they survive deploys and restarts.
class StatCounter < ApplicationRecord
  # One statement, so simultaneous visitors are all counted. A failed count never breaks the site.
  def self.increment(name)
    upsert({ name: name, value: 1 }, unique_by: :name, on_duplicate: Arel.sql("value = value + 1"))
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.warn("Could not count #{name}: #{error.class}: #{error.message}")
  end

  def self.totals
    pluck(:name, :value).to_h
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.warn("Counters unavailable: #{error.class}: #{error.message}")
    {}
  end
end
