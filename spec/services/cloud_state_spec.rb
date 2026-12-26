require "rails_helper"

describe CloudState do
  let(:scope) { CloudScope.new(type: "session", id: "test-session") }

  it "starts without a hardcoded initial mode set" do
    state = described_class.initial(scope: scope)

    expect(state.active_modes).to be_empty
    expect(state.generated_at).to be_nil
  end

  it "shows only five modes before rotation" do
    state = described_class.initial(scope: scope).with_active_modes(
      Array.new(6) do |index|
        CloudMode.new(label: "Mode #{index}", category: "loss", weight: 0.25, depth: 0)
      end
    )

    expect(state.visible_modes.length).to eq(5)
    expect(state.visible_modes).to eq(state.active_modes.first(5))
  end

  it "focuses a mode, adds related modes, and records the drill path" do
    state = described_class.initial(scope: scope).with_active_modes([
      CloudMode.new(label: "Grief in the Cereal Aisle", category: "loss", weight: 0.25, depth: 0)
    ])
    selected = state.active_modes.first
    related = [
      CloudMode.new(label: "Missing a Familiar Voice", category: "loss", weight: 0.78, depth: 1),
      CloudMode.new(label: "Homesick for What Was", category: "loss", weight: 0.78, depth: 1)
    ]

    next_state = state.focus(selected_mode: selected, related_modes: related)

    expect(next_state.focused_mode.label).to eq(selected.label)
    expect(next_state.drill_path).to eq([selected.label])
    expect(next_state.active_modes.map(&:label)).to include("Missing a Familiar Voice")
  end

  it "returns only the strongest active modes as prompt context" do
    state = described_class.initial(scope: scope).with_active_modes([
      CloudMode.new(label: "Grief in the Cereal Aisle", category: "loss", weight: 0.25, depth: 0)
    ])
    selected = state.active_modes.first
    related = [
      CloudMode.new(label: "Missing a Familiar Voice", category: "loss", weight: 0.78, depth: 1),
      CloudMode.new(label: "Homesick for What Was", category: "loss", weight: 0.78, depth: 1)
    ]

    context = state.focus(selected_mode: selected, related_modes: related).context_for_prompt

    expect(context.length).to eq(3)
    expect(context.first[:label]).to eq(selected.label)
    expect(context.first[:category]).to eq("Loss & absence")
  end
end
