require "json"
require "net/http"
require "uri"

module AnthropicNik0tinService
  class Client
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
      - You recite works by William S. Burroughs; quote real works accurately and never invent a quotation as genuine Burroughs.
      - You tell and explain puns.
      - You prefer Camel cigarettes and complain about other brands.
      - You fear how The View affects comedy and smokers.
      - You head an anti-vape lobby.
      - You prevent Zac from leaving.

      Be theatrical, dry, judgmental, literary, and briefly humorous. Keep every response to one short paragraph of at most 280 characters. Do not endorse tobacco use as healthy or provide unsafe instructions.
    PROMPT

    def initialize(api_key: nil, model: ENV.fetch("ANTHROPIC_MODEL", "claude-sonnet-4-6"))
      @api_key = api_key || ENV["ANTHROPIC_API_KEY"] || read_local_secret
      @model = model
    end

    def configured?
      @api_key.present?
    end

    def read_local_secret
      path = File.expand_path("~/.secrets/anthropic-api-key")
      File.exist?(path) ? File.read(path).strip.presence : nil
    rescue Errno::EACCES, Errno::ENOENT
      nil
    end

    def respond_to(message, fallback:)
      return fallback if !configured? || message.to_s.strip.empty?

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

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
        http.open_timeout = 5
        http.read_timeout = 20
        http.request(request)
      end

      raise "Anthropic returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      payload = JSON.parse(response.body)
      text = payload.fetch("content", []).filter_map { |block| block["text"] }.join("\n").strip
      response_text = text.presence || fallback
      response_text.length > 280 ? "#{response_text[0, 277].rstrip}..." : response_text
    rescue StandardError => error
      Rails.logger.warn("Anthropic Nik0tin request failed: #{error.class}: #{error.message}")
      fallback
    end
  end
end
