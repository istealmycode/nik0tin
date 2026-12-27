require "rails_helper"

describe "Suffering cloud", type: :request do
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:generator) { double("generator") }

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    allow(AnthropicNik0tinService::Client).to receive(:new).and_return(generator)
    allow(generator).to receive(:generate_initial_modes).and_return([
      { label: "A New Suffering Mode", category: "loss" }
    ])
    allow(generator).to receive(:generate_related_modes).and_return([
      { label: "Missing a Familiar Voice", category: "loss" }
    ])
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
end
