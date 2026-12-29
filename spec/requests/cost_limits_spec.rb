require "rails_helper"

describe "Cost limits", type: :request do
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:replies) { [] }

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    allow(RefreshOpeningCloudJob).to receive(:perform_later)
    allow(RegenerateCloudModesJob).to receive(:perform_later)
    stub_const("ENV", ENV.to_h.merge("ANTHROPIC_API_KEY" => "test-key", "VISITOR_ACTION_LIMIT" => "2"))
    allow_any_instance_of(AnthropicNik0tinService::Client).to receive(:call_anthropic) do
      replies << :paid
      { "content" => [{ "text" => "Live answer" }] }
    end
  end

  def chat(message, headers: {})
    post "/chat", params: { message: message }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body).fetch("response")
  end

  it "opens the page without a paid call and refreshes the shared cloud once" do
    3.times do
      reset!
      get "/"
      expect(response.body).to include("Longing for Return")
    end

    expect(replies).to be_empty
    expect(RefreshOpeningCloudJob).to have_received(:perform_later).once
  end

  it "switches a busy visitor to canned replies even if they drop their cookies" do
    expect(chat("first distinct question")).to eq("Live answer")
    reset!
    expect(chat("completely different subject")).to eq("Live answer")
    reset!
    expect(chat("another unrelated thing entirely")).not_to eq("Live answer")
    expect(replies.size).to eq(2)
  end

  it "counts visitors separately on Render and ignores the header elsewhere" do
    2.times { |i| chat("warmup number #{i}", headers: { "CF-Connecting-IP" => "203.0.113.#{i}" }) }
    expect(chat("vapes?", headers: { "CF-Connecting-IP" => "203.0.113.9" })).not_to eq("Live answer")

    stub_const("ENV", ENV.to_h.merge("RENDER" => "true"))
    expect(chat("tell me something brand new", headers: { "CF-Connecting-IP" => "203.0.113.9" })).to eq("Live answer")
  end

  it "passes the limit on to background cloud regeneration" do
    3.times { post "/load-cigarette", params: { brand: "Winston" }, as: :json }

    expect(RegenerateCloudModesJob).to have_received(:perform_later).with(kind_of(Hash), 2, paid: true)
    expect(RegenerateCloudModesJob).to have_received(:perform_later).with(kind_of(Hash), 3, paid: false)
  end

  it "rejects oversized cloud labels" do
    post "/cloud/select", params: { mode: "x" * 61, category: "loss" }, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(replies).to be_empty
  end
end
