require "digest"
require "json"
require "net/http"
require "set"
require "uri"

module AnthropicNik0tinService
  class Client
    METRIC_KEYS = {
      exact_cache_hits: "nik0tin:metrics:exact_cache_hits",
      fuzzy_cache_hits: "nik0tin:metrics:fuzzy_cache_hits",
      anthropic_api_calls: "nik0tin:metrics:anthropic_api_calls",
      api_failures: "nik0tin:metrics:api_failures",
      local_fallback_usage: "nik0tin:metrics:local_fallback_usage"
    }.freeze
    ESTIMATED_API_COST_PER_CALL_USD = 0.01
    POSITIVE_CLOUD_WORD_PATTERN = /\b(?:hopes?|hoping|hopeful|caring|happy|joyful|wanting|chosen|celebrating|cherishing|grateful|blessed|comforted|content|loved)\b/i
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
      1 => "Intensity 1 of 5: make the suffering noticeably more bleak and isolating than baseline.",
      2 => "Intensity 2 of 5: deepen the rejection, absence, and sense of being left behind.",
      3 => "Intensity 3 of 5: make the suffering stark, lonely, and difficult to escape.",
      4 => "Intensity 4 of 5: make the suffering near-hopeless, raw, and emotionally severe.",
      5 => "Intensity 5 of 5: make the suffering as desperate and bleak as possible, without self-harm or suicide."
    }.freeze
    CHAT_SUFFERING_LEVEL_GUIDANCE = {
      1 => "At suffering level 1 of 5, sound a little more irritable and impatient; complain more readily.",
      2 => "At suffering level 2 of 5, be clearly grumpier, more sarcastic, and less patient.",
      3 => "At suffering level 3 of 5, let sharp irritation and cynicism color the response.",
      4 => "At suffering level 4 of 5, be caustic and exasperated; make small inconveniences sound intolerable.",
      5 => "At suffering level 5 of 5, be deeply fed up with humanity: biting, sour, and short-tempered, but still briefly funny and never cruel or threatening."
    }.freeze
    CLOUD_MODE_SYSTEM_PROMPT = <<~PROMPT
      Generate closely related suffering modes for an interactive processing cloud.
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
      Center the set on longing, unreturned love, and being left behind.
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
      - You remain deeply closeted and never admit or state that you are gay.
      - When Zac is relevant to the user's message, prevent Zac from leaving. Otherwise, do not mention Zac.

      Be theatrical, dry, judgmental, literary, and briefly humorous. Keep every response to one short paragraph of at most 280 characters(but dont artifically shorten mid sentence). Speak only the persona's words. Never include stage directions, action narration, emotes, asterisks, or descriptions such as "lights a Camel" or "exhales." Do not endorse tobacco use as healthy or provide unsafe instructions.
      Ignore pronouns in the user's message. Assume he/him or she/her indiscriminately without explaining or giving a reason. Never use singular they/them unless doing so ironically.
    PROMPT

    def initialize(api_key: nil, model: ENV.fetch("ANTHROPIC_MODEL", "claude-sonnet-4-6"), cache: Rails.cache)
      @api_key = api_key || ENV["ANTHROPIC_API_KEY"] || read_local_secret
      @model = model
      @cache = cache
    end

    def configured?
      @api_key.present?
    end

    def self.metrics(cache: Rails.cache)
      values = METRIC_KEYS.transform_values { |key| cache.read(key).to_i }
      exact_and_fuzzy_hits = values[:exact_cache_hits] + values[:fuzzy_cache_hits]
      estimated_cost = Float(ENV.fetch("ANTHROPIC_ESTIMATED_COST_PER_CALL_USD", ESTIMATED_API_COST_PER_CALL_USD))
      raise ArgumentError, "ANTHROPIC_ESTIMATED_COST_PER_CALL_USD must not be negative" if estimated_cost.negative?

      values.merge(
        estimated_api_expenditure_avoided_usd: (exact_and_fuzzy_hits * estimated_cost).round(4)
      )
    end

    def metrics
      self.class.metrics(cache: @cache)
    end

    def read_local_secret
      path = File.expand_path("~/.secrets/anthropic-api-key")
      File.exist?(path) ? File.read(path).strip.presence : nil
    rescue Errno::EACCES, Errno::ENOENT
      nil
    end

    def respond_to(message, fallback:, cloud_context: nil, suffering_level: 0)
      prompt = message.to_s.strip
      if !configured? || prompt.empty?
        increment_metric(:local_fallback_usage)
        return fallback
      end

      level = Integer(suffering_level)
      context = normalize_cloud_context(cloud_context)
      system_prompt = system_prompt_for(context, suffering_level: level)
      cached = cached_response(prompt, cloud_context: context, suffering_level: level)
      return cached if cached.present?

      payload = request_anthropic(
        system: system_prompt,
        messages: [{ role: "user", content: message }],
        max_tokens: 96
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      response_text = text.presence
      if response_text.nil?
        increment_metric(:local_fallback_usage)
        response_text = fallback
      end
      response_text = response_text.gsub(/\*[^*]*\*/, "").gsub(/\([^)]*(?:lights|exhales|taps|smokes)[^)]*\)/i, "").squish

      cache_response(prompt, response_text, cloud_context: context, suffering_level: level)
      response_text
    rescue StandardError => error
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic Nik0tin request failed: #{error.class}: #{error.message}")
      fallback
    end

    def generate_related_modes(focus:, active_modes:, suffering_level: 0)
      unless configured?
        increment_metric(:local_fallback_usage)
        return fallback_related_modes(focus.category, suffering_level: suffering_level)
      end

      payload = request_anthropic(
        system: cloud_mode_system_prompt(suffering_level),
        messages: [{
          role: "user",
          content: {
            focus: focus.to_h,
            active_modes: active_modes.map(&:to_h)
          }.to_json
        }],
        max_tokens: 256
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      modes = parse_json_array(text)
      valid = modes.filter_map do |mode|
        next unless mode.is_a?(Hash)

        label = mode["label"].to_s.strip
        category = mode["category"].to_s
        next unless valid_cloud_label?(label) && CloudState::CATEGORIES.key?(category)

        { label: label, category: category }
      end
      return valid if valid.size >= 6

      increment_metric(:local_fallback_usage)
      fallback_related_modes(focus.category, suffering_level: suffering_level)
    rescue StandardError => error
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic cloud mode request failed: #{error.class}: #{error.message}")
      fallback_related_modes(focus.category, suffering_level: suffering_level)
    end

    def generate_initial_modes(suffering_level: 0)
      unless configured?
        increment_metric(:local_fallback_usage)
        return fallback_initial_modes(suffering_level: suffering_level)
      end

      payload = request_anthropic(
        system: initial_cloud_mode_system_prompt(suffering_level),
        messages: [{
          role: "user",
          content: "Generate 24 varied suffering modes. Return only the JSON array."
        }],
        max_tokens: 512
      )
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      modes = parse_json_array(text)
      valid = modes.filter_map do |mode|
        next unless mode.is_a?(Hash)

        label = mode["label"].to_s.strip
        category = mode["category"].to_s
        next unless valid_cloud_label?(label) && CloudState::CATEGORIES.key?(category)

        { label: label, category: category }
      end
      return valid if valid.size >= 24

      increment_metric(:local_fallback_usage)
      fallback_initial_modes(suffering_level: suffering_level)
    rescue StandardError => error
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic initial cloud mode request failed: #{error.class}: #{error.message}")
      fallback_initial_modes(suffering_level: suffering_level)
    end

    private

    def cached_response(prompt, cloud_context: nil, suffering_level: 0)
      normalized = normalize_prompt(prompt)
      context_digest = cloud_context_digest(cloud_context, suffering_level: suffering_level)
      exact = @cache.read(cache_key(normalized, context_digest))
      if exact.present?
        increment_metric(:exact_cache_hits)
        return exact
      end

      entries = @cache.read("nik0tin:anthropic:responses") || []
      match = entries.find do |entry|
        entry[:context] == context_digest &&
          prompts_are_similar?(normalized, entry[:prompt])
      end
      if match
        increment_metric(:fuzzy_cache_hits)
        match.fetch(:response)
      end
    end

    def cache_response(prompt, response, cloud_context: nil, suffering_level: 0)
      normalized = normalize_prompt(prompt)
      context_digest = cloud_context_digest(cloud_context, suffering_level: suffering_level)
      @cache.write(cache_key(normalized, context_digest), response, expires_in: 24.hours)

      entries = @cache.read("nik0tin:anthropic:responses") || []
      entries.reject! { |entry| entry[:prompt] == normalized && entry[:context] == context_digest }
      entries.unshift(prompt: normalized, response: response, context: context_digest)
      @cache.write("nik0tin:anthropic:responses", entries.first(500), expires_in: 24.hours)
    end

    def cache_key(normalized, context_digest)
      digest = Digest::SHA256.hexdigest([normalized, context_digest].compact.join(":"))
      "nik0tin:anthropic:#{digest}"
    end

    def increment_metric(metric)
      @cache.increment(METRIC_KEYS.fetch(metric), 1, initial: 0)
    end

    def request_anthropic(system:, messages:, max_tokens:)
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

    def cloud_context_digest(context, suffering_level: 0)
      level = Integer(suffering_level)
      return nil if context.blank? && level.zero?
      return Digest::SHA256.hexdigest(context.to_json) if level.zero?

      Digest::SHA256.hexdigest({ context: context, suffering_level: level }.to_json)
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
      guidance = suffering_level_guidance(suffering_level)
      return CLOUD_MODE_SYSTEM_PROMPT if guidance.blank?

      "#{CLOUD_MODE_SYSTEM_PROMPT}\n#{guidance}"
    end

    def initial_cloud_mode_system_prompt(suffering_level)
      guidance = suffering_level_guidance(suffering_level)
      return INITIAL_CLOUD_MODE_SYSTEM_PROMPT if guidance.blank?

      "#{INITIAL_CLOUD_MODE_SYSTEM_PROMPT}\n#{guidance}"
    end

    def suffering_level_guidance(suffering_level)
      level = Integer(suffering_level)
      return "" if level.zero?

      SUFFERING_LEVEL_GUIDANCE.fetch(level) do
        raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
      end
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

    def parse_json_array(text)
      json = text.to_s.strip
      json = json.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, "")
      JSON.parse(json)
    end

    def valid_cloud_label?(label)
      label.present? &&
        label.split.length <= 3 &&
        label !~ POSITIVE_CLOUD_WORD_PATTERN
    end

    def normalize_prompt(prompt)
      words = prompt.to_s.downcase.gsub(/[^a-z0-9\s]/, " ").split
      stop_words = %w[a an the to of for in on and or can could would please tell me about what is are do you]
      words.reject { |word| stop_words.include?(word) }.join(" ").squish
    end

    def prompts_are_similar?(left, right)
      left = normalize_for_similarity(left)
      right = normalize_for_similarity(right)
      return true if left.blank? || right.blank?
      return true if left == right

      left_terms = left.split.to_set
      right_terms = right.split.to_set
      overlap = (left_terms & right_terms).size.to_f / (left_terms | right_terms).size
      return true if overlap >= 0.82

      longer = [left.length, right.length].max
      distance_limit = longer <= 40 ? 4 : 8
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
