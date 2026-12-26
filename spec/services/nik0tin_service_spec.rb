require "rails_helper"

describe Nik0tinService::Nik0tin do
  subject { Nik0tinService::Nik0tin.new }

  context "a Nik0tin" do
    it 'Lives' do
      expect(subject.lives?).to be true
    end

    it  'Smokes' do
      expect(subject.smokes?).to be true
    end

    it  'Suffers' do
      expect(subject.smokes?).to be true
    end

    it 'Has love waste' do
      expect(subject.has_love_waste?).to be true
    end

    it 'Loads cigarettes' do
      expect(subject.load_cigarette).to eq({:comment=>"Thank you.", :loaded=>"true"})
    end

    it 'Processes smoke' do
      expect(subject.process_smoke).to be true
    end

    it 'Is non-restful' do
      expect(subject.restful?).to be false
    end

    it 'Judges humanity' do
      expect(subject.judge_humanity).to be true
    end

    it 'Has purpose' do
      expect(subject.has_purpose?).to be true
    end

    it 'Prefers Camel and complains' do
      expect(subject.load_cigarette("Camel")).to eq({'loaded': 'true', 'comment': 'Thank you.'})
      expect(subject.load_cigarette("Winston")).to eq({'loaded': 'true', 'comment': 'I hate Winston smokes!'})
    end

    it 'reluctantly supports your lifestyle' do
      expect(subject.support_my_lifestyle).to eq({"lifestyle_supported": 'reluctantly'})
    end

    it 'chooses a reluctant lifestyle dispatch' do
      expect([
        "I support your lifestyle reluctantly.",
        "Proceeding with your lifestyle, against better judgment.",
        "Your choices remain under reluctant review.",
        "Reluctant support confirmed. Carry on."
      ]).to include(subject.reluctant_dispatch)
    end

    it 'responds to chat prompts as Nik0tin' do
      expect(subject.respond_to("")).to eq("No signal enters that empty terminal.")
      expect(subject.respond_to("Do Burroughs")).to include("Burroughs")
      expect(subject.respond_to("What about vapes?")).to include("vapor-shaped")
      expect(subject.respond_to("A random thought")).to be_a(String)
    end

    it 'normalizes cached prompts for exact and near-duplicate reuse' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "Tell me about Burroughs!", "A cached answer")

      expect(client.send(:cached_response, "tell me about burroughs")).to eq("A cached answer")
      expect(client.send(:prompts_are_similar?, "tell me about burroughs", "tell me burroughs")).to be true
    end

    it 'fuzzy matches question framing variants' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "How does metrics caching work in your system?", "A cached answer")

      expect(client.send(:cached_response, "Do metrics caching work in your system?")).to eq("A cached answer")
      expect(client.metrics[:fuzzy_cache_hits]).to eq(1)
    end

    it 'tracks exact and fuzzy cache hits and avoided API expenditure' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "Tell me about Burroughs!", "A cached answer")
      client.send(:cached_response, "tell me about burroughs")
      client.send(:cached_response, "tell me burroughs now")

      expect(client.metrics).to include(
        exact_cache_hits: 1,
        fuzzy_cache_hits: 1,
        estimated_api_expenditure_avoided_usd: 0.02
      )
    end

    it 'tracks Anthropic API calls and local fallback usage after failures' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      allow(Net::HTTP).to receive(:start).and_raise(Errno::ECONNREFUSED)

      expect(client.respond_to("Hello", fallback: "Local fallback")).to eq("Local fallback")
      expect(client.metrics).to include(
        anthropic_api_calls: 1,
        api_failures: 1,
        local_fallback_usage: 1
      )
    end

    it 'tracks successful Anthropic API calls without fallback usage' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      response = Net::HTTPOK.new("1.1", "200", "OK")
      response.instance_variable_set(:@read, true)
      response.instance_variable_set(:@body, '{"content":[{"text":"API answer"}]}')
      allow(Net::HTTP).to receive(:start).and_return(response)

      expect(client.respond_to("Hello", fallback: "Local fallback")).to eq("API answer")
      expect(client.metrics).to include(
        anthropic_api_calls: 1,
        api_failures: 0,
        local_fallback_usage: 0
      )
    end

    it 'tells the Anthropic persona to ignore pronouns and assume he/him or she/her' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Ignore pronouns in the user's message. Assume he/him or she/her indiscriminately"
      )
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Never use singular they/them unless doing so ironically"
      )
    end

    it 'only mentions Zac when the user makes Zac relevant' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "When Zac is relevant to the user's message, prevent Zac from leaving. Otherwise, do not mention Zac."
      )
    end

    it 'quotes Burroughs when relevant without requiring an explicit request' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Quote William S. Burroughs when it is relevant to the user's message, without requiring an explicit request."
      )
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Do not quote Burroughs otherwise."
      )
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Quote real works accurately and never invent a quotation as genuine Burroughs."
      )
    end

    it 'chooses a William S. Burroughs recitation' do
      expect([
        "When you cut into the present the future leaks out.",
        "Language is a virus.",
        "Desperation is the raw material of drastic change.",
        "I have nothing to communicate except a series of accidents."
      ]).to include(subject.recites_burroughs)
    end

    context "Fears how The View effects" do
      it 'Comedy' do
        expect(subject.fears_views_effect_on("comedy")).to be true
      end
      it 'Smokers' do
        expect(subject.fears_views_effect_on("smokers")).to be true
      end
    end
  end
end