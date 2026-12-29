# How many times visitors have clicked each phrase in the suffering cloud.
class PhraseClick < ApplicationRecord
  # One statement, so simultaneous clicks are all counted. A failed count never breaks the cloud.
  def self.record(phrase)
    upsert({ phrase: RelatedTermSet.normalize(phrase), clicks: 1 }, unique_by: :phrase, on_duplicate: Arel.sql("clicks = clicks + 1"))
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.warn("Could not count a phrase click: #{error.class}: #{error.message}")
  end

  def self.top(limit)
    order(clicks: :desc, id: :desc).limit(limit).pluck(:phrase, :clicks)
  end
end
