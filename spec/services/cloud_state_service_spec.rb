require "rails_helper"

describe CloudStateService do
  let(:scope) { CloudScope.new(type: "session", id: "test-session") }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:store) { CloudStateStore::SessionStore.new(cache: cache) }
  let(:generator) { double("generator") }
  let(:service) { described_class.new(store: store, generator: generator, scope: scope) }

  it "generates and caches initial modes through the agent" do
    allow(generator).to receive(:generate_initial_modes).and_return([
      { label: "A New Suffering Mode", category: "loss" }
    ])

    state = service.current

    expect(state.active_modes.first.label).to eq("A New Suffering Mode")
    expect(state.generated_at).to be_present
    expect(service.current.active_modes.first.label).to eq("A New Suffering Mode")
  end

  it "steers the state toward a selected suffering mode" do
    allow(generator).to receive(:generate_initial_modes).and_return([
      { label: "Grief in the Cereal Aisle", category: "loss" }
    ])
    allow(generator).to receive(:generate_related_modes).and_return([
      { label: "Missing a Familiar Voice", category: "loss" },
      { label: "Homesick for What Was", category: "loss" }
    ])

    state = service.select(label: "Grief in the Cereal Aisle", category: "loss")

    expect(state.focused_mode.label).to eq("Grief in the Cereal Aisle")
    expect(state.drill_path).to eq(["Grief in the Cereal Aisle"])
    expect(state.active_modes.map(&:label)).to include("Missing a Familiar Voice")
  end

  it "rejects unknown categories" do
    expect {
      service.select(label: "A suffering mode", category: "unknown")
    }.to raise_error(ArgumentError, "Unknown suffering category")
  end
end
