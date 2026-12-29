require "rails_helper"

describe "Metrics page" do
  def store(phrase, level, *labels)
    RelatedTermSet.store(phrase, level, labels.map { |label| { label: label, category: "loss" } })
  end

  it "shows stored phrases with their related phrases" do
    3.times { |i| store("Forgotten Slowly", 0, "Name Slipped Away", "Unique Term#{i}") }
    store("Forgotten Slowly", 4, "name slipped away")
    store("Nobody Came", 0, "<b>Bold</b> Label")

    get "/metrics"
    expect(response.body).to include("forgotten slowly", "Level 0: 3/3", "Level 4: 1/3", "Unique Term2", "&lt;b&gt;Bold")

    get "/metrics.json"
    expect(response.parsed_body).to include(
      "stored_phrases" => 2, "related_phrases" => 5, "saved_sets" => 5, "full_phrase_levels" => 1, "phrase_levels" => 3
    )
  end

  it "loads with nothing saved" do
    get "/metrics"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Nothing saved yet")
  end

  it "loads when the database is unavailable" do
    allow(RelatedTermSet).to receive(:totals).and_raise(ActiveRecord::StatementInvalid, "no such table")
    allow(RelatedTermSet).to receive(:recent_phrases).and_raise(ActiveRecord::StatementInvalid, "no such table")

    get "/metrics"
    expect(response.body).to include("Saved phrases are unavailable")
    get "/metrics.json"
    expect(response.parsed_body).to include("anthropic_api_calls")
  end

  it "counts clicks served from saved phrases as money not spent" do
    client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new)
    allow(TopUpRelatedTermsJob).to receive(:perform_later)
    store("Forgotten Slowly", 0, "Name Slipped Away")
    focus = CloudMode.new(label: "Forgotten Slowly", category: "loss", weight: 1.0, depth: 1)
    2.times { client.generate_related_modes(focus: focus, active_modes: []) }

    expect(client.metrics).to include(saved_phrase_hits: 2, estimated_api_expenditure_avoided_usd: 0.009)
  end

  it "keeps the site working when counts cannot be saved" do
    allow(StatCounter).to receive(:upsert).and_raise(ActiveRecord::StatementInvalid, "database is locked")
    allow(StatCounter).to receive(:pluck).and_raise(ActiveRecord::StatementInvalid, "database is locked")

    expect { StatCounter.increment(:api_failures) }.not_to raise_error
    get "/metrics"
    expect(response).to have_http_status(:ok)
  end
end
