require "rails_helper"

describe "Metrics page" do
  def store(phrase, level, *labels)
    RelatedTermSet.store(phrase, level, labels.map { |label| { label: label, category: "loss" } })
  end

  it "totals what is stored without listing it" do
    3.times { |i| store("Forgotten Slowly", 0, "Name Slipped Away", "Unique Term#{i}") }
    store("Forgotten Slowly", 4, "name slipped away")
    store("Nobody Came", 0, "<b>Bold</b> Label")

    get "/metrics"
    expect(response.body).not_to include("Unique Term2")

    get "/metrics.json"
    expect(response.parsed_body).to include(
      "stored_phrases" => 2, "related_phrases" => 5, "saved_sets" => 5, "full_phrase_levels" => 1, "phrase_levels" => 3
    )
  end

  it "loads with nothing saved" do
    get "/metrics"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("No clicks counted yet")
  end

  it "loads when the database is unavailable" do
    allow(RelatedTermSet).to receive(:totals).and_raise(ActiveRecord::StatementInvalid, "no such table")
    allow(PhraseClick).to receive(:top).and_raise(ActiveRecord::StatementInvalid, "no such table")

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

  it "lists the ten most clicked phrases, most clicked first" do
    12.times { |i| (i + 1).times { PhraseClick.record("Phrase Number#{i}") } }
    PhraseClick.record("PHRASE  number11")
    PhraseClick.record("<b>x</b>")

    get "/metrics"
    names = Nokogiri::HTML(response.body).css(".top-phrases li").map { |item| item.text.squish }
    expect(names.size).to eq(10)
    expect(names.first).to eq("phrase number11 13 clicks")
    expect(names.last).to eq("phrase number2 3 clicks")
  end

  it "counts accepted cloud clicks only" do
    allow_any_instance_of(AnthropicNik0tinService::Client).to receive(:live_related_modes).and_return(nil)
    get "/"
    label = Nokogiri::HTML(response.body).at_css("[data-label]")["data-label"]
    post "/cloud/select", params: { mode: label, category: "loss" }, as: :json
    expect(response).to have_http_status(:ok)
    post "/cloud/select", params: { mode: "Made Up Phrase", category: "loss" }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    expect(PhraseClick.top(10)).to eq([[label.downcase, 1]])
  end

  it "keeps the cloud working when a click cannot be counted" do
    allow(PhraseClick).to receive(:upsert).and_raise(ActiveRecord::StatementInvalid, "database is locked")
    expect { PhraseClick.record("Forgotten Slowly") }.not_to raise_error
  end
end
