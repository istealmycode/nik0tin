# A question someone asked Nik0tin and what he said, so that repeats get the original answer back.
# Shared by every visitor and kept on disk, so only messages that are plainly harmless are saved.
class ChatReply < ApplicationRecord
  MAX_REUSES = 3
  KEPT_FOR = 30.days
  LONGEST_SAVED = 25 # words
  SAFE_WORDS = Rails.root.join("config/chat_safe_words.txt").readlines.grep_v(/\A#/).flat_map(&:split).to_set.freeze
  NAMES_BY_PRONOUN = Rails.root.join("config/chat_first_names.txt").read.gsub(/^#.*/, "").scan(/\[(\w+)\]([^\[]+)/)
    .to_h { |pronoun, names| [pronoun, names.split.to_set.freeze] }.freeze
  FIRST_NAMES = NAMES_BY_PRONOUN.values.reduce(:|).freeze
  # Capitals inside a sentence usually mean a name. These are the ones that do not.
  KNOWN_CAPITALS = %w[Burroughs Camel Camels Winston Winstons Marlboro Marlboros Newport Newports Nik0tin Nikotin
    Surgeon General Senator Senate Congress President God].to_set.freeze
  # Three or more words without one of these are not a sentence, and could be a passphrase.
  SENTENCE_WORDS = %w[a an the is are was were do does did don't can could should would will have has who what what's when
    where why how which you your tell say give show explain describe].to_set.freeze
  RISKY_REPLY_PATTERN = /@|https?:|www\.|\d{3,}/i

  scope :reusable, ->(level) { where(suffering_level: level, reuses: ...MAX_REUSES, created_at: KEPT_FOR.ago..) }

  # Credentials, full names, numbers, and the like must never be saved. Spotting them all is impossible, so this
  # works the other way around: only plain sentences made entirely of listed everyday words are accepted.
  def self.safe?(message)
    # "Tell me about..." is a question, not something about the visitor.
    text = message.to_s.tr("’", "'").gsub(/\b(tell|give|show) (?:me|us)\b/i, '\1')
      .gsub(/\bmy name(?: is|'s)\b/i, "the name is")
    return false unless text.match?(/\A[A-Za-z0' ,.?!]+\z/)

    words = text.scan(/[A-Za-z0']+/)
    return false if words.empty? || words.size > LONGEST_SAVED
    return false unless words.all? { |word| listed?(word.downcase) || first_name?(word) }
    return false if (words.size > 2 || words.any? { |word| first_name?(word) }) && words.none? { |word| SENTENCE_WORDS.include?(word.downcase) }

    # A name beside another name, or before any other capital, could be a full name.
    return false if words.each_cons(2).any? { |word, following| first_name?(word) && (first_name?(following) || following.match?(/\A[A-Z]/)) }

    text.split(/[.?!]+/).all? do |sentence|
      sentence.scan(/[A-Za-z0']+/).drop(1).all? { |word| word == word.downcase || KNOWN_CAPITALS.include?(word) || first_name?(word) }
    end
  end

  def self.listed?(word)
    SAFE_WORDS.include?(word) || SAFE_WORDS.include?(word.delete_suffix("s"))
  end
  private_class_method :listed?

  # Listed words win, so "will you" is not about anyone called Will unless it is capitalized mid-sentence.
  def self.first_name?(word)
    FIRST_NAMES.include?(word.downcase) && (!listed?(word.downcase) || word.match?(/\A[A-Z]/))
  end

  # Capitalized first names in a message, leaving out everyday words such as "will".
  def self.typed_names(message)
    message.to_s.scan(/[[:alpha:]]+/).map(&:downcase).uniq.select { |word| FIRST_NAMES.include?(word) && !listed?(word) }.map(&:capitalize)
  end

  # The only way in. Takes the message as typed, because the question key hides capitals and symbols.
  def self.store(message, level, response)
    prompt = QuestionKey.for(message)
    where(suffering_level: level, prompt: prompt).or(where(reuses: MAX_REUSES..)).or(where(created_at: ...KEPT_FOR.ago)).delete_all
    return unless safe?(message) && !response.match?(RISKY_REPLY_PATTERN)

    create!(prompt: prompt, wording: QuestionKey.wording(message), suffering_level: level, response: response)
  end

  # The reply that has just been used up, so the next one can be different.
  def self.worn_out(message, level)
    where(suffering_level: level, prompt: QuestionKey.for(message), reuses: MAX_REUSES..).last&.response
  end

  # Takes one reuse. False when simultaneous visitors have already used up the last one.
  def claim
    self.class.where(id: id, reuses: ...MAX_REUSES).update_all("reuses = reuses + 1") == 1
  end
end
