require "rails_helper"

describe "Suffering cloud", type: :request do
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:generator) { double("generator") }

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    allow(AnthropicNik0tinService::Client).to receive(:new).and_return(generator)
    allow(generator).to receive(:generate_initial_modes) do |suffering_level: 0|
      [{ label: "Suffering Level #{suffering_level}", category: "loss" }]
    end
    allow(generator).to receive(:generate_related_modes).and_return([
      { label: "Missing a Familiar Voice", category: "loss" }
    ])
    allow(RegenerateCloudModesJob).to receive(:perform_later)
  end

  it "renders the cloud pane on the main page" do
    get "/"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("cloud-stage")
    expect(response.body).to include('data-position="0"')
    expect(response.body).to include("left:25%;top:20%")
    expect(response.body).to include("--float-x-start:")
    expect(response.body).to include("cloud-legend")
    expect(response.body).to include("Category legend")
    expect(response.body).not_to include("SUFFERING CLOUD")
    expect(response.body).not_to include("Choose a mode to steer the processing")
  end

  it "selects a suffering mode and returns the updated state" do
    post "/cloud/select", params: {
      mode: "Grief in the Cereal Aisle",
      category: "loss"
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).fetch("focused_mode").fetch("label")).to eq(
      "Grief in the Cereal Aisle"
    )
  end

  it "returns a pack load before generating cloud modes" do
    expect(generator).not_to receive(:generate_initial_modes)
    expect(RegenerateCloudModesJob).to receive(:perform_later).with(kind_of(Hash), 1)

    post "/load-cigarette", params: { brand: "Winston" }, as: :json

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).fetch("cloud_state")).to include(
      "suffering_level" => 1,
      "modes_pending" => true
    )
  end

  it "renders Nik0tin's private persona status on the main page" do
    get "/"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Persona status / restricted")
    expect(response.body).to include("Deeply closeted")
    expect(response.body).not_to include("Never admits being gay")
  end

  it "keeps persona status off the metrics page and JSON" do
    get "/metrics"

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Deeply closeted")
    expect(response.body).not_to include("Gay status")

    get "/metrics.json"

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).not_to have_key("deeply_closeted")
    expect(JSON.parse(response.body)).not_to have_key("admits_being_gay")
  end

  it "deepens cloud suffering with each non-Camel load and resets it with Camel" do
    get "/"
    baseline_label = "Suffering Level 0"
    expect(generator).not_to receive(:generate_initial_modes)
    expect(RegenerateCloudModesJob).to receive(:perform_later)
      .with(kind_of(Hash), anything)
      .exactly(6).times

    post "/load-cigarette", params: { brand: "Winston" }, as: :json
    first_state = JSON.parse(response.body).fetch("cloud_state")
    expect(first_state.fetch("suffering_level")).to eq(1)
    expect(first_state.fetch("modes_pending")).to be(true)
    expect(first_state.fetch("active_modes").first.fetch("label")).to eq(baseline_label)

    post "/load-cigarette", params: { brand: "Lucky Strike" }, as: :json
    second_state = JSON.parse(response.body).fetch("cloud_state")
    expect(second_state.fetch("scope")).to eq(first_state.fetch("scope"))
    expect(second_state.fetch("suffering_level")).to eq(2)
    expect(second_state.fetch("active_modes").first.fetch("label")).to eq(baseline_label)

    4.times { post "/load-cigarette", params: { brand: "Winston" }, as: :json }
    max_state = JSON.parse(response.body).fetch("cloud_state")
    expect(max_state.fetch("suffering_level")).to eq(5)

    post "/load-cigarette", params: { brand: "Camel" }, as: :json
    reset_state = JSON.parse(response.body).fetch("cloud_state")
    expect(reset_state.fetch("suffering_level")).to eq(0)
    expect(reset_state.fetch("modes_pending")).to be(true)
    expect(reset_state.fetch("active_modes").first.fetch("label")).to eq(baseline_label)
  end

  it "passes the current suffering level into direct-terminal responses" do
    post "/load-cigarette", params: { brand: "Winston" }, as: :json
    terminal = double("Anthropic terminal")
    allow(AnthropicNik0tinService::Client).to receive(:new).and_return(terminal)
    expect(terminal).to receive(:respond_to).with(
      "Hello",
      fallback: a_string_ending_with("My patience is already thinning."),
      cloud_context: [],
      suffering_level: 1
    ).and_return("The answer is less patient.")

    post "/chat", params: { message: "Hello" }, as: :json

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).fetch("response")).to eq("The answer is less patient.")
  end

  it "returns the stored cloud state for asynchronous regeneration polling" do
    post "/load-cigarette", params: { brand: "Winston" }, as: :json
    expected_scope = JSON.parse(response.body).fetch("cloud_state").fetch("scope")

    get "/cloud/state", as: :json

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include(
      "scope" => expected_scope,
      "suffering_level" => 1,
      "modes_pending" => true
    )
  end
end
