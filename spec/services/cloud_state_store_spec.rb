require "rails_helper"

describe CloudStateStore::SessionStore do
  let(:scope) { CloudScope.new(type: "session", id: "test-session") }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:store) { described_class.new(cache: cache) }

  it "round-trips a session-scoped cloud state through the cache" do
    initial = store.load(scope: scope)
    selected = initial.active_modes.first
    state = initial.focus(
      selected_mode: selected,
      related_modes: [
        CloudMode.new(label: "Missing a Familiar Voice", category: "loss", weight: 0.78, depth: 1)
      ]
    )

    store.save(scope: scope, state: state)
    loaded = store.load(scope: scope)

    expect(loaded.focused_mode.label).to eq(selected.label)
    expect(loaded.scope.to_h).to eq(scope.to_h)
  end
end
