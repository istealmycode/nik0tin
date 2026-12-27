require "rails_helper"

describe RegenerateCloudModesJob do
  it "regenerates modes for the pending suffering level" do
    cache = ActiveSupport::Cache::MemoryStore.new
    allow(Rails).to receive(:cache).and_return(cache)
    scope = CloudScope.new(type: "session", id: "test-session")
    store = CloudStateStore::SessionStore.new(cache: cache)
    store.save(scope: scope, state: CloudState.initial(scope: scope).with_suffering_level(level: 3))
    generator = double("generator")
    allow(AnthropicNik0tinService::Client).to receive(:new).and_return(generator)
    expect(generator).to receive(:generate_initial_modes).with(suffering_level: 3).and_return([
      { label: "A Darker Suffering Mode", category: "loss" }
    ])

    described_class.perform_now(scope.to_h, 3)

    state = store.load(scope: scope)
    expect(state.suffering_level).to eq(3)
    expect(state.active_modes.first.label).to eq("A Darker Suffering Mode")
    expect(state.modes_pending?).to be(false)
  end
end
