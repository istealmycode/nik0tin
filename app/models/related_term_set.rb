# One saved answer from Claude: the modes related to a phrase at a suffering level.
# Shared by every visitor, so a phrase is only paid for until it has a few sets.
class RelatedTermSet < ApplicationRecord
  SETS_PER_PHRASE = 3

  scope :for_phrase, ->(phrase, level) { where(phrase: normalize(phrase), suffering_level: level) }

  def self.normalize(phrase)
    phrase.to_s.squish.downcase
  end

  def self.full?(phrase, level)
    for_phrase(phrase, level).count >= SETS_PER_PHRASE
  end

  def self.store(phrase, level, modes)
    create!(phrase: normalize(phrase), suffering_level: level, terms: modes)
  end

  # Prefers the set that repeats least of what is already on screen.
  def self.pick(phrase, level, showing: [])
    seen = showing.map { |label| normalize(label) }
    set = for_phrase(phrase, level).to_a.shuffle.min_by do |candidate|
      candidate.terms.count { |term| seen.include?(normalize(term["label"])) }
    end
    set&.terms&.map(&:symbolize_keys)
  end

  def self.totals
    per_level = group(:phrase, :suffering_level).count
    {
      stored_phrases: distinct.count(:phrase),
      related_phrases: connection.select_value(<<~SQL).to_i,
        SELECT COUNT(DISTINCT LOWER(json_extract(term.value, '$.label')))
        FROM related_term_sets, json_each(related_term_sets.terms) AS term
      SQL
      saved_sets: per_level.values.sum,
      full_phrase_levels: per_level.values.count { |sets| sets >= SETS_PER_PHRASE },
      phrase_levels: per_level.size
    }
  end

  # The most recently added phrases, each with its sets grouped by suffering level.
  def self.recent_phrases(limit)
    phrases = group(:phrase).order(Arel.sql("MAX(id) DESC")).limit(limit).pluck(:phrase)
    sets = where(phrase: phrases).order(:suffering_level, :id).group_by(&:phrase)
    phrases.map { |phrase| [phrase, sets.fetch(phrase).group_by(&:suffering_level)] }
  end
end
