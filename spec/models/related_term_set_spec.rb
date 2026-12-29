require "rails_helper"

describe RelatedTermSet do
  let(:client) { AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new) }
  let(:focus) { CloudMode.new(label: "Forgotten Slowly", category: "loneliness", weight: 1.0, depth: 1) }
  let(:calls) { [] }

  before do
    allow(client).to receive(:call_anthropic) do
      calls << :paid
      labels = Array.new(12) { |i| { label: "Set#{calls.size} Term#{i}", category: "loss" } }
      { "content" => [{ "text" => labels.to_json }] }
    end
  end

  def related(level: 0, showing: [focus], from: client)
    from.generate_related_modes(focus: focus, active_modes: showing, suffering_level: level)
  end

  it "asks Claude for three sets per phrase and level, then serves them free" do
    6.times { related }
    expect(calls.size).to eq(3)

    related(level: 5)
    expect(calls.size).to eq(4)
  end

  it "shares sets regardless of capitalization and rotates away from what is on screen" do
    3.times { related }
    shown = related
    focus_again = CloudMode.new(label: "FORGOTTEN  slowly", category: "loneliness", weight: 1.0, depth: 1)
    showing = shown.map { |mode| CloudMode.new(**mode, weight: 1.0, depth: 1) }

    fresh = client.generate_related_modes(focus: focus_again, active_modes: showing)

    expect(calls.size).to eq(3)
    expect(fresh.map { |mode| mode[:label] } & shown.map { |mode| mode[:label] }).to be_empty
  end

  it "gives visitors over the limit saved terms instead of canned ones" do
    related
    limited = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new, paid: false)

    expect(related(from: limited).first[:label]).to eq("Set1 Term0")
    expect(calls.size).to eq(1)
  end

  it "never saves canned terms" do
    allow(client).to receive(:call_anthropic).and_raise(Errno::ECONNREFUSED)

    expect(related).not_to be_empty
    expect(described_class.count).to eq(0)
  end

  it "keeps working when the database is unavailable" do
    allow(described_class).to receive(:for_phrase).and_raise(ActiveRecord::StatementInvalid, "no such table")
    allow(described_class).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "no such table")

    expect(related.first[:label]).to eq("Set1 Term0")
  end
end
