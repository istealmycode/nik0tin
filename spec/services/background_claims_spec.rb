require "rails_helper"
require "tmpdir"

# Production uses the file cache, which treats expired entries differently from the memory cache.
describe "Background work claimed through the file cache" do
  include ActiveSupport::Testing::TimeHelpers

  around { |example| Dir.mktmpdir { |dir| @dir = dir; example.run } }

  let(:cache) { ActiveSupport::Cache::FileStore.new(@dir) }
  let(:client) { AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache) }

  it "requests another top-up once the previous claim expires" do
    allow(TopUpRelatedTermsJob).to receive(:perform_later)
    focus = CloudMode.new(label: "Forgotten Slowly", category: "loneliness", weight: 1.0, depth: 1)
    RelatedTermSet.store(focus.label, 0, [{ label: "Name Slipping Out", category: "loss" }])

    2.times { client.generate_related_modes(focus: focus, active_modes: []) }
    expect(TopUpRelatedTermsJob).to have_received(:perform_later).once

    travel(11.seconds) { client.generate_related_modes(focus: focus, active_modes: []) }
    expect(TopUpRelatedTermsJob).to have_received(:perform_later).twice
  end

  it "refreshes the opening cloud again after it expires" do
    allow(RefreshOpeningCloudJob).to receive(:perform_later)

    2.times { client.opening_modes }
    expect(RefreshOpeningCloudJob).to have_received(:perform_later).once

    travel(25.hours) { client.opening_modes }
    expect(RefreshOpeningCloudJob).to have_received(:perform_later).twice
  end
end
