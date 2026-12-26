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

    def respond_to(message, fallback:)
      prompt = message.to_s.strip
      if !configured? || prompt.empty?
        increment_metric(:local_fallback_usage)
        return fallback
      end

      cached = cached_response(prompt)
      return cached if cached.present?

      api_call_started = false
      uri = URI("https://api.anthropic.com/v1/messages")
      request = Net::HTTP::Post.new(uri)
      request["x-api-key"] = @api_key
      request["anthropic-version"] = "2023-06-01"
      request["content-type"] = "application/json"
      request.body = {
        model: @model,
        max_tokens: 96,
        system: SYSTEM_PROMPT,
        messages: [{ role: "user", content: message }]
      }.to_json

      api_call_started = true
      increment_metric(:anthropic_api_calls)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
        http.open_timeout = 5
        http.read_timeout = 20
        http.request(request)
      end

      raise "Anthropic returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      payload = JSON.parse(response.body)
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      response_text = text.presence
      if response_text.nil?
        increment_metric(:local_fallback_usage)
        response_text = fallback
      end
      response_text = response_text.gsub(/\*[^*]*\*/, "").gsub(/\([^)]*(?:lights|exhales|taps|smokes)[^)]*\)/i, "").squish

      cache_response(prompt, response_text)
      response_text
    rescue StandardError => error
      increment_metric(:api_failures) if api_call_started
      increment_metric(:local_fallback_usage)
      Rails.logger.warn("Anthropic Nik0tin request failed: #{error.class}: #{error.message}")
      fallback
    end

    private

    def cached_response(prompt)
      normalized = normalize_prompt(prompt)
      exact = @cache.read(cache_key(normalized))
      if exact.present?
        increment_metric(:exact_cache_hits)
        return exact
      end

      entries = @cache.read("nik0tin:anthropic:responses") || []
      match = entries.find do |entry|
        prompts_are_similar?(normalized, entry[:prompt])
      end
      if match
        increment_metric(:fuzzy_cache_hits)
        match.fetch(:response)
      end
    end

    def cache_response(prompt, response)
      normalized = normalize_prompt(prompt)
      @cache.write(cache_key(normalized), response, expires_in: 24.hours)

      entries = @cache.read("nik0tin:anthropic:responses") || []
      entries.reject! { |entry| entry[:prompt] == normalized }
      entries.unshift(prompt: normalized, response: response)
      @cache.write("nik0tin:anthropic:responses", entries.first(500), expires_in: 24.hours)
    end

    def cache_key(normalized)
      "nik0tin:anthropic:#{Digest::SHA256.hexdigest(normalized)}"
    end

    def increment_metric(metric)
      @cache.increment(METRIC_KEYS.fetch(metric), 1, initial: 0)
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
