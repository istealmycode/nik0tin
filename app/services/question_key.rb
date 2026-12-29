# Boils a question down to its meaning, so rewordings share a key: "Why are you smoking so much?" and
# "how come you smoke cigarettes" both become "why you smoke". Two questions match only when every
# meaningful word matches, in order, so "like" never matches "hate". A missed match costs one Claude
# call; a wrong one gives the wrong answer.
class QuestionKey
  PHRASES = {
    /\b(?:how come|what makes|what made|for what reason|what(?: is|'s) (?:the|your) reason(?: that| for)?)\b/ => "why",
    /\A(?:please )?(?:can|could|would|will) you (?:please )?(?=(?:tell|give|show|explain|describe|say)\b)/ => "",
    /\b(tell|give|show) (?:me|us)\b/ => '\1',
    /\bwhat do you (?:think|feel|believe) (?:of|about)\b/ => "opinion",
    /\bhow do you feel about\b/ => "opinion",
    /\bwhat(?: is|'s| are) your (?:opinions?|thoughts?|thinking|feelings?) (?:of|on|about)\b/ => "opinion",
    /\bwhat do you do for (?:work|money|a living|a job)\b/ => "what is your job",
    /\bwhat(?: is|'s) your work\b/ => "what is your job",
    /\b(?:cigarettes? brand|brand of cigarettes?)\b/ => "brand",
    /\b(?:so|very|too|that) much\b|\ba lot\b|\ball the time\b/ => " ",
    /\bfunny joke\b/ => "joke",
    /\bgive up\b/ => "quit"
  }.freeze
  SAME = {
    "smoke" => %w[smoking smoked smoker cigarette cigarettes], "vape" => %w[vaping vaped vaper], "child" => %w[children kid],
    "hello" => %w[hi hey], "what" => %w[which whats], "you" => %w[your yours], "quit" => %w[quitting stop stopping],
    "past" => %w[did was were], "person" => %w[people], "not" => %w[no], "movie" => %w[film], "die" => %w[dying died],
    "give" => %w[tell show], "thank" => %w[thanks]
  }.flat_map { |word, others| others.map { |other| [other, word] } }.to_h.freeze
  PADDING = %w[a an the of to that is are am be been being please really very so just actually seriously honestly ever even
    exactly].to_set.freeze
  KEEP_WHOLE = %w[doing being meaning news].to_set.freeze
  QUESTION_WORDS = %w[why what who when where how whose].freeze

  # The wording without capitals or punctuation, for telling a word-for-word repeat from a rewording.
  def self.wording(message)
    message.to_s.downcase.tr("’", "'").gsub(/[^a-z0-9' ]/, " ").squish
  end

  def self.for(message)
    text = wording(message).gsub("can't", "can not").gsub("won't", "will not").gsub(/n't\b/, " not").gsub(/\b(what|who|how|where|that|there|it)'s\b/, '\1 is')
      .gsub(/\b(you|they)'(?:re|ve|ll)\b/, '\1')
    PHRASES.each { |pattern, replacement| text = text.gsub(pattern, replacement).squish }

    words = text.split.map { |word| base(word) }
    # "Do" is only grammar at the front of a question: "what do you do" keeps the second one.
    helper = QUESTION_WORDS.include?(words.first) ? 1 : 0
    words.delete_at(helper) if words[helper] == "do" && words.size > helper + 1
    meaningful = words.reject { |word| PADDING.include?(word) }.chunk_while { |left, right| left == right }.map(&:first)
    # "Which brand is your favorite" and "what is your favorite brand" ask the same thing.
    meaningful.sort! if meaningful.include?("favorite")
    meaningful.join(" ").presence || wording(message)
  end

  def self.base(word)
    return SAME[word] if SAME.key?(word)
    return "do" if word == "does"
    return word if KEEP_WHOLE.include?(word) || word.length < 4

    stems = [word.delete_suffix("s")]
    if (stem = word[/\A(.{2,})(?:ing|ed)\z/, 1])
      stems.push(stem, "#{stem}e", stem.sub(/(.)\1\z/, '\1'))
    end
    known = stems.find { |candidate| candidate != word && ChatReply::SAFE_WORDS.include?(candidate) }
    known ? SAME.fetch(known, known) : word
  end
  private_class_method :base
end
