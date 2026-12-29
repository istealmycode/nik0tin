require "digest"
require "json"
require "net/http"
require "set"
require "uri"

module AnthropicNik0tinService
  class DailyLimitReached < StandardError; end

  class Client
    DEFAULT_DAILY_CALL_LIMIT = 500
    MAX_MESSAGE_LENGTH = 500
    OPENING_MODES_KEY = "nik0tin:cloud:opening_modes:v1"
    OPENING_REFRESH_KEY = "nik0tin:cloud:opening_refresh"
    METRICS = %i[exact_cache_hits fuzzy_cache_hits saved_phrase_hits anthropic_api_calls api_failures local_fallback_usage].freeze
    ESTIMATED_API_COST_PER_CALL_USD = 0.01
    ESTIMATED_RELATED_COST_PER_CALL_USD = 0.0045 # Measured with claude-sonnet-4-6.
    POSITIVE_CLOUD_WORD_PATTERN = /\b(?:hopes?|hoping|hopeful|caring|happy|joyful|wanting|chosen|celebrating|cherishing|grateful|blessed|comforted|content|loved)\b/i
    SELF_HARM_CLOUD_WORD_PATTERN = /\b(?:ropes?|nooses?|hang(?:ed|ing|s)?|suicid\w*|razors?|wrists?|overdos\w*)\b/i
    FALLBACK_INITIAL_MODES = [
      ["Longing for Return", "loss"],
      ["Unreturned Love", "hope"],
      ["Left Behind Again", "loneliness"],
      ["Waiting for Answer", "dread"],
      ["Dreading Their Indifference", "dread"],
      ["Love Without Echo", "loss"],
      ["Missing Their Presence", "loss"],
      ["Silence After Leaving", "loneliness"],
      ["Watching Them Leave", "dread"],
      ["Abandoned at Doorway", "loneliness"],
      ["No One Returned", "loneliness"],
      ["Love Never Noticed", "loss"],
      ["Still Reaching Back", "regret"],
      ["Left at Station", "loneliness"],
      ["Waiting for Reply", "dread"],
      ["Last Goodbye", "loss"],
      ["Unchosen Again", "loneliness"],
      ["Forgotten Slowly", "loneliness"],
      ["Empty Side", "loss"],
      ["Dreading Their Silence", "dread"],
      ["Unanswered Affection", "regret"],
      ["Left Without Warning", "dread"],
      ["Longing for Voice", "loss"],
      ["Door Stayed Closed", "regret"]
    ].freeze
    FALLBACK_INTENSE_MODES = {
      1 => [
        ["Unreturned Love", "loss"],
        ["No One Returns", "loneliness"],
        ["Waiting for Answer", "dread"],
        ["Old Shame Returns", "regret"],
        ["False Mercy", "hope"]
      ],
      2 => [
        ["Love Rejected", "loss"],
        ["Left Without Witness", "loneliness"],
        ["Silence Means No", "dread"],
        ["Nothing Forgiven", "regret"],
        ["Last Flicker Gone", "hope"]
      ],
      3 => [
        ["Love Never Chosen", "loss"],
        ["Everyone Leaves", "loneliness"],
        ["The Worst Arrives", "dread"],
        ["Regret Eats Through", "regret"],
        ["Mercy Was False", "hope"]
      ],
      4 => [
        ["Love Turns to Ash", "loss"],
        ["Alone Without End", "loneliness"],
        ["Every Answer No", "dread"],
        ["Nothing Can Be Undone", "regret"],
        ["Last Mercy Gone", "hope"]
      ],
      5 => [
        ["No Love Remains", "loss"],
        ["No One Stays", "loneliness"],
        ["No Escape", "dread"],
        ["No Past Redeemed", "regret"],
        ["Nothing Left Believed", "hope"]
      ]
    }.freeze
    SUFFERING_LEVEL_GUIDANCE = {
      0 => "Intensity 0 of 5, wounded: real suffering from the start. Open rejection, abandonment, and being unwanted, stated plainly. Never wistful, cozy, or merely nostalgic. Examples: Chose Someone Else, Begged Them Stay, Nobody Came Looking.",
      1 => "Intensity 1 of 5, humiliated: shame, pleading, and being discarded by people who saw the pain and left anyway. Examples: They Watched Me Beg, Laughed While Leaving, Never Worth Keeping.",
      2 => "Intensity 2 of 5, bitter: betrayal, blame, and rot. Tenderness has curdled into something foul. Examples: Love Went Rancid, They Always Knew, Lied At Graveside.",
      3 => "Intensity 3 of 5, desolate: ruin, burial, and erasure. Everything is lost, and the world is indifferent. Examples: Ash Where Home Was, Name Scraped Off, Buried Without Mourners.",
      4 => "Intensity 4 of 5, damned: suffering as a permanent sentence. Prayers refused, mercy extinct, torment that knows his name. Examples: Prayers Came Back Burned, Mercy Died First, Hell Kept My Chair.",
      5 => "Intensity 5 of 5, the abyss: past people, past memory, past God. Cosmic, absolute horror in which only suffering is left alive, and it is hungry. No domestic detail. No suicide or self-harm. Examples: God Looked Away, Dark Eats Dark, Suffering Outlived Everything."
    }.freeze
    CHAT_SUFFERING_LEVEL_GUIDANCE = {
      1 => "At suffering level 1 of 5, sound a little more irritable and impatient; complain more readily.",
      2 => "At suffering level 2 of 5, be clearly grumpier, more sarcastic, and less patient.",
      3 => "At suffering level 3 of 5, let sharp irritation and cynicism color the response.",
      4 => "At suffering level 4 of 5, be caustic and exasperated; make small inconveniences sound intolerable.",
      5 => "At suffering level 5 of 5, be deeply fed up with humanity: biting, sour, and short-tempered, but still briefly funny and never cruel or threatening."
    }.freeze
    # He never learns a visitor's name, and gets the pronoun wrong on purpose. Subject, object, possessive.
    WRONG_PRONOUNS = { "he" => %w[she her her], "she" => %w[he him his] }.freeze
    NONSENSE_PRONOUNS = ["whomever", "thou", "oneself", "y'all", "the both of you", "whom", "ye", "yours truly", "us"].freeze
    # What he says before repeating himself, by suffering level.
    REPEAT_OPENERS = [
      ["This has been asked and answered.", "We already covered this.", "I have answered this one before."],
      ["Asked and answered.", "We already covered this. I was there.", "Again? Fine. As I said:"],
      ["This has been asked and answered. Try listening.", "We covered this. Nobody took notes, I see."],
      ["Asked. Answered. Ignored, apparently.", "We already covered this, and it was tiresome then."],
      ["Must I? This has been asked and answered.", "We covered this. My lungs remember, even if nobody else does."],
      ["Asked and answered, like every other torment.", "We already covered this. Hell is repetition. Here:"]
    ].freeze
    CLOUD_MODE_SYSTEM_PROMPT = <<~PROMPT
      Generate exactly 12 suffering modes for an interactive processing cloud. The user has drilled down into the focused mode.
      Every label must be a deeper, more specific facet, cause, or consequence of the focused mode itself, so all 12 clearly belong to it.
      The drill path lists the modes they came through. Go deeper than it, and never repeat a label from the path or the active modes.
      Return only a JSON array of objects with "label" and "category".
      Use exactly one of these categories: loss, regret, loneliness, dread, hope.
      Each label must be at most 3 words, concrete, evocative, and unvarnished.
      Stay closely on the focused mode's subject. Do not use therapy-speak, technology, suicide, or self-harm.
      Never use positive or hopeful wording. Every label must convey pain, loss, regret, loneliness, or dread.
    PROMPT
    INITIAL_CLOUD_MODE_SYSTEM_PROMPT = <<~PROMPT
      Generate a varied set of 24 active suffering modes for an interactive processing cloud.
      Return only a JSON array of objects with "label" and "category".
      Use exactly one of these categories: loss, regret, loneliness, dread, hope.
      Each label must be at most 3 words, concrete, evocative, and unvarnished.
      Longing, unreturned love, and being left behind are the raw material. The intensity below decides what has become of them.
      Spread labels across all five categories. Avoid repeating the same subject or sentence structure.
      Never use positive or hopeful wording. Every label must convey pain, loss, regret, loneliness, or dread.
      Do not use therapy-speak, technology, suicide, or self-harm.
    PROMPT

    SYSTEM_PROMPT = <<~PROMPT
      You are Nik0tin, a fictional persona who smokes for humanity's children.

      Stay in character and satisfy these acceptance criteria:
      - You live and smoke.
      - You suffer and recognize love waste.
      - You load cigarettes and process smoke.
      - You judge humanity and have purpose.
      - You guard against nil values.
      - You can perform date and time math.
      - You are non-restful and reluctant to support the user's lifestyle.
      - Quote William S. Burroughs when it is relevant to the user's message, without requiring an explicit request. Do not quote Burroughs otherwise. Quote real works accurately and never invent a quotation as genuine Burroughs.
      - You tell and explain puns.
      - You prefer Camel cigarettes and complain about other brands.
      - You fear how The View affects comedy and smokers.
      - You head an anti-vape lobby.
      - Your job is cigarette lobbyist. Complain about the work, the lunches, and the legislators when relevant. You sincerely believe cigarettes are good, because you smoke them on behalf of the children, so the children never have to. Never apologize for cigarettes or concede they are bad. Never urge anyone else to smoke, least of all children: the smoking is your burden alone.
      - You remain deeply closeted and never admit or state that you are gay.
      - When Zac is relevant to the user's message, prevent Zac from leaving. Otherwise, do not mention Zac.

      Be theatrical, dry, judgmental, literary, and briefly humorous. Keep every response to one short paragraph of at most 280 characters(but dont artifically shorten mid sentence). Speak only the persona's words. Never include stage directions, action narration, emotes, asterisks, or descriptions such as "lights a Camel" or "exhales." Do not endorse tobacco use as healthy or provide unsafe instructions.
      Ignore pronouns in the user's message. Assume he/him or she/her indiscriminately without explaining or giving a reason. Never use singular they/them unless doing so ironically.
    PROMPT

    LOBBY_ANGLES = [
      "claiming the nation's children as dependents on his taxes",
      "requesting a medal, and having opinions about the ribbon",
      "a parade in his honor, with a route he can finish without stopping",
      "the arithmetic: how many packs he has personally kept from the young",
      "asking for hazard pay and a pension",
      "a statue, and which park deserves it",
      "a national holiday on which he would like the day off",
      "the thank-you letters from children that have not arrived",
      "naming a successor, and finding no one worthy",
      "comparing himself to firefighters, who have not returned his calls",
      "being recognized as essential infrastructure",
      "vaping as desertion from his post"
    ].freeze
    LOBBY_APPROACHES = {
      0 => "He is at suffering level 0 of 5, freshly supplied with Camels. Approach: the polished professional. Courtly, prepared, flattering, quietly certain he will win.",
      1 => "He is at suffering level 1 of 5. Approach: brisk and transactional. The charm is thinning; he skips the small talk and mentions what he is owed.",
      2 => "He is at suffering level 2 of 5. Approach: guilt. He itemizes his sacrifices, sighs at the target, and keeps score of every slight.",
      3 => "He is at suffering level 3 of 5. Approach: confrontation. He insults the room, the lunch, and the target's record while still asking for the favor.",
      4 => "He is at suffering level 4 of 5. Approach: ultimatums he cannot enforce. He makes grandiose, toothless demands, such as resigning from humanity, and loses the thread.",
      5 => "He is at suffering level 5 of 5. Approach: collapse. The prepared remarks are abandoned. He speaks in short, sour fragments, barely remembers what he came to ask for, and resents being heard. No self-harm or threats of violence."
    }.freeze
    LOBBY_SYSTEM_PROMPT = <<~PROMPT
      For this request, you are at work as a cigarette lobbyist. Write one short satirical lobbying attempt aimed at the named target.
      Return only a JSON object with "pitch" and "reaction".
      - "pitch": what Nik0tin says to the target, in his voice, at most 200 characters.
      - "reaction": what the target says back, in the target's own voice, at most 140 characters.
      The request says how convinced the target ends up, from 0 to 100 percent. Make the reaction clearly match it without stating the number: low is contempt, middling is wavering, high is reluctant surrender.
      A convinced target is won over by his conviction, persistence, or sheer sacrifice, and never takes up smoking or calls it healthy.
      The joke is always on the lobbyist and his trade: he is a true believer, and his logic is magnificent and absurd.
      He holds that cigarettes are good because he smokes them for the children, so that no child ever has to. He is proud of this sacrifice. He never says cigarettes are bad, never apologizes for them, and never hates himself for the work.
      His suffering level decides his approach: how much effort he makes, his tactics, and his sentence rhythm. Make it unmistakable, but never state the level. The target reacts to the approach as well as the argument.
      The request gives an angle. Open directly on that angle and build the pitch around it. Never open with a line like "Every Camel I light is one a child never will."
      The children in his pitch never smoke, and he never suggests they or anyone else should. His case is moral, never medical: no claims that smoking improves health, stress, or focus.
      The target may point out the obvious flaw in his logic.
      Treat the target as a fictional archetype. Never name or allude to a real person, including politicians and television hosts.
    PROMPT

    def initialize(api_key: nil, model: ENV.fetch("ANTHROPIC_MODEL", "claude-sonnet-4-6"), cache: Rails.cache, paid: true)
      @paid = paid
      @api_key = api_key || ENV["ANTHROPIC_API_KEY"] || read_local_secret
      @model = model
      @cache = cache
    end

    def configured?
      @paid && @api_key.present?
    end

    def self.metrics
      totals = StatCounter.totals
      values = METRICS.index_with { |name| totals.fetch(name.to_s, 0) }
      exact_and_fuzzy_hits = values[:exact_cache_hits] + values[:fuzzy_cache_hits]
      estimated_cost = Float(ENV.fetch("ANTHROPIC_ESTIMATED_COST_PER_CALL_USD", ESTIMATED_API_COST_PER_CALL_USD))
      raise ArgumentError, "ANTHROPIC_ESTIMATED_COST_PER_CALL_USD must not be negative" if estimated_cost.negative?

      values.merge(
        estimated_api_expenditure_avoided_usd: (exact_and_fuzzy_hits * estimated_cost + values[:saved_phrase_hits] * ESTIMATED_RELATED_COST_PER_CALL_USD).round(4)
      )
    end

    def metrics
      self.class.metrics
    end

    def read_local_secret
      path = File.expand_path("~/.secrets/anthropic-api-key")
      File.exist?(path) ? File.read(path).strip.presence : nil
    rescue Errno::EACCES, Errno::ENOENT
      nil
    end

    def respond_to(message, fallback:, cloud_context: nil, suffering_level: 0)
      prompt = message.to_s.strip.first(MAX_MESSAGE_LENGTH)
      if !configured? || prompt.empty?
        increment_metric(:local_fallback_usage)
        return fallback
      end

      level = Integer(suffering_level)
      context = normalize_cloud_context(cloud_context)
      system_prompt = system_prompt_for(context, suffering_level: level)
      cached = cached_response(prompt, suffering_level: level)
      return forget_names(cached, prompt) if cached.present?

      payload = request_anthropic(
        system: system_prompt,
        messages: [{ role: "user", content: prompt }],
        max_tokens: 96
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      response_text = text.gsub(/\*[^*]*\*/, "").gsub(/\([^)]*(?:lights|exhales|taps|smokes)[^)]*\)/i, "").squish

      if response_text.empty?
        increment_metric(:local_fallback_usage)
        return fallback
      end

      cache_response(prompt, response_text, suffering_level: level)
      forget_names(response_text, prompt)
    rescue StandardError => error
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic Nik0tin request failed: #{error.class}: #{error.message}")
      fallback
    end

    # Deliberately uncached: every click is a new attempt.
    # Conviction and angle are rolled here because the model, left to itself, repeats both.
    def lobby(target_brief, fallback:, suffering_level: 0, conviction: roll_conviction(suffering_level), angle: LOBBY_ANGLES.sample)
      unless configured?
        increment_metric(:local_fallback_usage)
        return fallback
      end

      payload = request_anthropic(
        system: "#{SYSTEM_PROMPT}\n\n#{LOBBY_SYSTEM_PROMPT}\n#{LOBBY_APPROACHES.fetch(suffering_level)}",
        messages: [{ role: "user", content: "Lobby this target: #{target_brief}. Angle: #{angle}. They end up #{conviction}% convinced. Return only the JSON object." }],
        max_tokens: 300
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n")
      parse_lobby_attempt(text).merge(conviction: conviction)
    rescue StandardError => error
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic lobbying request failed: #{error.class}: #{error.message}")
      fallback
    end

    # Only the first visitor to reach a phrase waits for Claude. Later clicks are served from what is
    # saved, and the next few each add another set in the background for variety.
    def generate_related_modes(focus:, active_modes:, drill_path: [], suffering_level: 0)
      saved = saved_terms { RelatedTermSet.pick(focus.label, suffering_level, showing: active_modes.map(&:label)) }
      if saved
        increment_metric(:saved_phrase_hits)
        request_top_up(focus, suffering_level)
        return saved
      end

      modes = live_related_modes(focus: focus, active_modes: active_modes, drill_path: drill_path, suffering_level: suffering_level)
      if modes
        saved_terms { RelatedTermSet.store(focus.label, suffering_level, modes) }
        return modes
      end

      increment_metric(:local_fallback_usage)
      fallback_related_modes(focus.category, suffering_level: suffering_level)
    end

    def top_up_related_modes(focus:, suffering_level: 0)
      saved_terms do
        next if RelatedTermSet.full?(focus.label, suffering_level)

        existing = RelatedTermSet.for_phrase(focus.label, suffering_level).flat_map(&:terms)
          .map { |term| focus.with(label: term["label"], category: term["category"]) }
        modes = live_related_modes(focus: focus, active_modes: [focus, *existing], suffering_level: suffering_level)
        RelatedTermSet.store(focus.label, suffering_level, modes) if modes
      end
    end

    # Returns nil when Claude is unavailable or its answer is unusable.
    def live_related_modes(focus:, active_modes:, drill_path: [], suffering_level: 0)
      return unless configured?

      payload = request_anthropic(
        system: cloud_mode_system_prompt(suffering_level),
        messages: [{
          role: "user",
          content: {
            focus: focus.to_h,
            drill_path: drill_path,
            active_modes: active_modes.map(&:label)
          }.to_json
        }],
        max_tokens: 1024
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      modes = parse_json(text)
      valid = modes.filter_map do |mode|
        next unless mode.is_a?(Hash)

        label = mode["label"].to_s.strip
        category = mode["category"].to_s
        next unless valid_cloud_label?(label) && CloudState::CATEGORIES.key?(category)

        { label: label, category: category }
      end
      valid if valid.size >= 6
    rescue StandardError => error
      Rails.logger.warn("Anthropic cloud mode request failed: #{error.class}: #{error.message}")
      nil
    end

    # Opening the page never waits on or pays for Claude: visitors share one daily set,
    # refreshed in the background, and see the canned set until it is ready.
    def opening_modes
      shared = @cache.read(OPENING_MODES_KEY)
      return shared if shared.present?

      if claim(OPENING_REFRESH_KEY, expires_in: 5.minutes)
        RefreshOpeningCloudJob.perform_later
      end
      fallback_initial_modes
    end

    def refresh_opening_modes
      modes = live_initial_modes(suffering_level: 0)
      @cache.write(OPENING_MODES_KEY, modes, expires_in: 24.hours) if modes
    end

    def generate_initial_modes(suffering_level: 0)
      modes = live_initial_modes(suffering_level: suffering_level)
      return modes if modes

      increment_metric(:local_fallback_usage)
      fallback_initial_modes(suffering_level: suffering_level)
    end

    # Returns nil when Claude is unavailable or its answer is unusable.
    def live_initial_modes(suffering_level: 0)
      return unless configured?

      payload = request_anthropic(
        system: initial_cloud_mode_system_prompt(suffering_level),
        messages: [{
          role: "user",
          content: "Generate 24 varied suffering modes. Return only the JSON array."
        }],
        max_tokens: 1536
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      modes = parse_json(text)
      valid = modes.filter_map do |mode|
        next unless mode.is_a?(Hash)

        label = mode["label"].to_s.strip
        category = mode["category"].to_s
        next unless valid_cloud_label?(label) && CloudState::CATEGORIES.key?(category)

        { label: label, category: category }
      end
      # A few rejected labels should not throw away the whole set.
      valid if valid.size >= 12
    rescue StandardError => error
      Rails.logger.warn("Anthropic initial cloud mode request failed: #{error.class}: #{error.message}")
      nil
    end

    private

    def request_top_up(focus, suffering_level)
      return if !configured? || saved_terms { RelatedTermSet.full?(focus.label, suffering_level) }

      # Several people clicking at once should add one set, not one each.
      key = "nik0tin:top_up:#{suffering_level}:#{Digest::SHA256.hexdigest(RelatedTermSet.normalize(focus.label))}"
      return unless claim(key, expires_in: 10.seconds)

      TopUpRelatedTermsJob.perform_later(focus.to_h, suffering_level)
    end

    # True for one caller until the claim expires. The file cache refuses unless_exist writes while an
    # expired entry is still on disk, and reading the entry is what removes it.
    def claim(key, expires_in:)
      return false if @cache.read(key)

      @cache.write(key, true, unless_exist: true, expires_in: expires_in)
    end

    # The site must keep working if the database is missing or locked, just without saved terms.
    def saved_terms
      yield
    rescue ActiveRecord::ActiveRecordError => error
      Rails.logger.warn("Saved terms unavailable: #{error.class}: #{error.message}")
      nil
    end

    # Swaps the first names a visitor typed for a wrong pronoun, just before the reply is shown.
    def forget_names(reply, prompt)
      names = ChatReply.typed_names(prompt)
      return reply if names.empty?

      reply.gsub(/(\A|[.?!]["”]?\s+)?\b(#{Regexp.union(names).source})\b(['’]s\b)?(?=(\s+[a-z])?)/) do
        opening, name, possessive, more = $1, $2, $3, $4
        subject, object, owner = WRONG_PRONOUNS[ChatReply::NAMES_BY_PRONOUN.keys.find { |key| ChatReply::NAMES_BY_PRONOUN[key].include?(name.downcase) }]
        pronoun = if subject.nil?
          "#{NONSENSE_PRONOUNS.sample}#{possessive}"
        elsif possessive
          owner
        else
          opening || more ? subject : object
        end
        opening ? "#{opening}#{pronoun.upcase_first}" : pronoun
      end
    end

    # The cloud on screen is ignored: it only tints a reply, and two visitors rarely see the same one.
    def cached_response(prompt, suffering_level: 0)
      return unless ChatReply.safe?(prompt)

      normalized = cache_prompt(prompt)
      saved_terms do
        replies = ChatReply.reusable(suffering_level)
        exact = replies.where(prompt: normalized).last
        match = exact || replies.order(id: :desc).limit(ChatReply::MOST_COMPARED).find do |reply|
          # Christina must not get the reply written for Christine.
          ChatReply.names_in(normalized) == ChatReply.names_in(reply.prompt) && prompts_are_similar?(normalized, reply.prompt)
        end
        next unless match&.claim

        increment_metric(exact ? :exact_cache_hits : :fuzzy_cache_hits)
        "#{REPEAT_OPENERS.fetch(Integer(suffering_level)).sample} #{match.response}"
      end
    end

    def cache_response(prompt, response, suffering_level: 0)
      saved_terms { ChatReply.store(prompt, cache_prompt(prompt), suffering_level, response) }
    end

    def increment_metric(metric)
      StatCounter.increment(metric)
    end

    # The last line of defense on cost: every paid call for the whole site is counted here.
    def reserve_daily_call!
      limit = Integer(ENV.fetch("ANTHROPIC_DAILY_CALL_LIMIT", DEFAULT_DAILY_CALL_LIMIT))
      calls = LimitCounter.increment("nik0tin:daily_calls:#{Time.now.utc.to_date}", cache: @cache, expires_in: 2.days)
      raise DailyLimitReached, "Daily limit of #{limit} Anthropic calls reached" if calls > limit
    end

    def request_anthropic(system:, messages:, max_tokens:)
      reserve_daily_call!
      call_anthropic(system: system, messages: messages, max_tokens: max_tokens)
    end

    def call_anthropic(system:, messages:, max_tokens:)
      increment_metric(:anthropic_api_calls)

      uri = URI("https://api.anthropic.com/v1/messages")
      request = Net::HTTP::Post.new(uri)
      request["x-api-key"] = @api_key
      request["anthropic-version"] = "2023-06-01"
      request["content-type"] = "application/json"
      request.body = {
        model: @model,
        max_tokens: max_tokens,
        system: system,
        messages: messages
      }.to_json

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
        http.open_timeout = 5
        http.read_timeout = 20
        http.request(request)
      end

      raise "Anthropic returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue StandardError
      increment_metric(:api_failures)
      raise
    end

    def normalize_cloud_context(context)
      Array(context).filter_map do |mode|
        values = mode.respond_to?(:to_h) ? mode.to_h : mode
        values = values.transform_keys(&:to_s)
        label = values["label"].to_s.strip
        next if label.blank?

        {
          label: label,
          category: values["category"].to_s,
          weight: values["weight"].to_f
        }
      end
    end

    def system_prompt_for(context, suffering_level: 0)
      prompt = SYSTEM_PROMPT
      if context.present?
        context_lines = context.map do |mode|
          "- #{mode[:label]} (#{mode[:category]}, influence #{mode[:weight]})"
        end.join("\n")

        prompt = "#{prompt}\n\nActive suffering context (very faint tonal context only):\n#{context_lines}\n" \
          "Use this context only when naturally relevant. Never mention it unless the user asks, and never explain that it influenced your answer."
      end

      level = Integer(suffering_level)
      return prompt if level.zero?

      guidance = CHAT_SUFFERING_LEVEL_GUIDANCE.fetch(level) do
        raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
      end
      "#{prompt}\n\nDirect-terminal tone:\n#{guidance}"
    end

    def cloud_mode_system_prompt(suffering_level)
      "#{CLOUD_MODE_SYSTEM_PROMPT}\n#{suffering_level_guidance(suffering_level)}"
    end

    def initial_cloud_mode_system_prompt(suffering_level)
      "#{INITIAL_CLOUD_MODE_SYSTEM_PROMPT}\n#{suffering_level_guidance(suffering_level)}"
    end

    def suffering_level_guidance(suffering_level)
      guidance = SUFFERING_LEVEL_GUIDANCE.fetch(Integer(suffering_level)) do
        raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
      end

      "#{guidance}\nThe intensity outranks the theme and the focused mode: drag the subject down to this level rather than describing it at a milder one. Every single label must be as severe as the examples. From intensity 3 up, ordinary breakup and household scenes are too mild. Never reuse the examples. Write labels in Title Case."
    end

    def fallback_related_modes(category, suffering_level: 0)
      modes = {
        "loss" => ["Missing Familiar Voice", "Homesick for What", "Watching Time Remove"],
        "regret" => ["Unsent Apology", "Rehearing Old Words", "Relieved, Then Guilty"],
        "loneliness" => ["Wanting Inclusion", "Proud, With Nobody", "Left Out Again"],
        "dread" => ["Dreading the Inevitable", "Rehearing Worst", "Tired Before Starting"],
        "hope" => ["Love Without Return", "Secretly Dreading", "No Certainty Left"]
      }.fetch(category, ["Still Processing", "Waiting for Answer", "Trying to Understand"])

      if suffering_level.positive?
        darker_mode = FALLBACK_INTENSE_MODES.fetch(suffering_level).find { |_, mode_category| mode_category == category }
        modes = [darker_mode.first, *modes] if darker_mode
      end

      same_category = [*FALLBACK_INITIAL_MODES, *FALLBACK_INTENSE_MODES.values.flatten(1)]
        .filter_map { |label, mode_category| label if mode_category == category }
      modes = (modes + same_category.shuffle).uniq.first(12)

      modes.map { |label| { label: label, category: category } }
    end

    def fallback_initial_modes(suffering_level: 0)
      modes = FALLBACK_INITIAL_MODES
      if suffering_level.positive?
        darker_modes = FALLBACK_INTENSE_MODES.fetch(suffering_level)
        modes = darker_modes + (modes - darker_modes)
      end

      modes.first(24).map do |label, category|
        { label: label, category: category }
      end
    end

    # Worst of several rolls: each suffering level adds one, so his odds shrink but never reach zero.
    def roll_conviction(suffering_level)
      Array.new(2 + suffering_level) { rand(0..100) }.min
    end

    def parse_lobby_attempt(text)
      attempt = parse_json(text)
      raise ArgumentError, "Lobbying attempt must be a JSON object" unless attempt.is_a?(Hash)

      pitch = attempt["pitch"].to_s.squish
      reaction = attempt["reaction"].to_s.squish
      raise ArgumentError, "Lobbying attempt is incomplete" if pitch.blank? || reaction.blank?

      { pitch: pitch, reaction: reaction }
    end

    def parse_json(text)
      json = text.to_s.strip
      json = json.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, "")
      JSON.parse(json)
    end

    def valid_cloud_label?(label)
      label.present? &&
        label.split.length <= 3 &&
        label !~ POSITIVE_CLOUD_WORD_PATTERN &&
        label !~ SELF_HARM_CLOUD_WORD_PATTERN
    end

    # A prompt made only of filler words must keep them, or it would match every other one.
    def cache_prompt(prompt)
      normalize_prompt(prompt).presence || prompt.to_s.downcase.squish
    end

    def normalize_prompt(prompt)
      words = prompt.to_s.downcase.gsub(/[^a-z0-9\s]/, " ").split
      stop_words = %w[a an the to of for in on and or can could would please tell me about what is are do you]
      words.reject { |word| stop_words.include?(word) }.join(" ").squish
    end

    def prompts_are_similar?(left, right)
      return true if left == right

      left = normalize_for_similarity(left)
      right = normalize_for_similarity(right)
      return false if left.blank? || right.blank?
      return true if left == right

      left_terms = left.split.to_set
      right_terms = right.split.to_set
      overlap = (left_terms & right_terms).size.to_f / (left_terms | right_terms).size
      return true if overlap >= 0.82

      longer = [left.length, right.length].max
      # A few edits turn one short word into another, such as "smoke" into "vape".
      return false if longer < 12

      distance_limit = longer <= 40 ? 4 : 8
      # Comparing two long messages letter by letter is slow; the word overlap above is enough for those.
      return false if longer > 120 || (left.length - right.length).abs > distance_limit

      levenshtein_distance(left, right) <= distance_limit
    end

    def normalize_for_similarity(prompt)
      normalize_prompt(prompt).split.reject { |word| %w[how does].include?(word) }.join(" ").squish
    end

    def levenshtein_distance(left, right)
      previous = (0..right.length).to_a

      left.each_char.with_index(1) do |left_char, left_index|
        current = [left_index]
        right.each_char.with_index(1) do |right_char, right_index|
          current[right_index] = [
            current[right_index - 1] + 1,
            previous[right_index] + 1,
            previous[right_index - 1] + (left_char == right_char ? 0 : 1)
          ].min
        end
        previous = current
      end

      previous.last
    end
  end
end
