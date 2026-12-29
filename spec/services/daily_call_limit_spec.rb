require "rails_helper"

describe "Daily Anthropic call limit" do
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:client) { AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache) }

  before do
    stub_const("ENV", ENV.to_h.merge("ANTHROPIC_DAILY_CALL_LIMIT" => "2"))
    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => "Live answer" }])
  end

  it "stops paying after the limit and starts again the next day" do
    fallback = { pitch: "Canned", reaction: "No.", conviction: 1 }
    3.times { client.lobby("a senator", fallback: fallback) }
    expect(client.respond_to("Hello", fallback: "Canned")).to eq("Canned")
    expect(client).to have_received(:call_anthropic).twice
    expect(client.metrics[:api_failures]).to eq(0)

    allow(Time).to receive(:now).and_return(Time.now + 1.day)
    expect(client.respond_to("Hello", fallback: "Canned")).to eq("Live answer")
  end

  it "counts exactly under concurrent requests with the file cache production uses" do
    Dir.mktmpdir do |dir|
      file_cache = ActiveSupport::Cache::FileStore.new(dir)
      allowed = Array.new(8) do
        Thread.new { Array.new(5) { VisitorLimit.new(address: "203.0.113.1", cache: file_cache, limit: 20).allow? } }
      end.flat_map(&:value).count(true)

      expect(allowed).to eq(20)
    end
  end

  it "shares a live opening cloud and never stores a failed one" do
    allow(RefreshOpeningCloudJob).to receive(:perform_later)
    client.refresh_opening_modes
    expect(client.opening_modes.first[:label]).to eq("Longing for Return")

    labels = Array.new(12) { |i| { label: "Live Mode #{i}", category: "loss" } }
    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => labels.to_json }])
    client.refresh_opening_modes
    expect(client.opening_modes).to eq(labels)
  end

  it "sends at most 500 characters of a chat message" do
    client.respond_to("a" * 5000, fallback: "Canned")
    expect(client).to have_received(:call_anthropic)
      .with(hash_including(messages: [{ role: "user", content: "a" * 500 }]))
  end
end
