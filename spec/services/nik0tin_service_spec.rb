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

    it 'uses the pronouns smoker/sufferer' do
      expect(subject.pronouns).to eq("smoker/sufferer")
      expect(subject.respond_to("What are your pronouns?")).to start_with("Smoker/sufferer.")
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include("Your own pronouns are smoker/sufferer")
    end

    it 'works as a cigarette lobbyist' do
      expect(subject.job).to eq("Cigarette lobbyist")
      expect(subject.respond_to("What do you do for a living?")).to start_with("Cigarette lobbyist.")
      expect(subject.respond_to("Are you a cigarette lobbyist?")).to start_with("Cigarette lobbyist.")
      expect(subject.respond_to("Got a cigarette?")).to include("smoke is already in the machinery")
    end

    it 'lobbies every target with a pitch, a reaction, and a conviction score' do
      described_class::LOBBY_TARGETS.each_key do |target|
        attempt = subject.lobby(target)

        expect(attempt[:pitch]).to be_present
        expect(attempt[:reaction]).to be_present
        expect(attempt[:conviction]).to be_between(0, 100)
      end
    end

    it 'lets suffering into the canned lobbying pitches' do
      expect(subject.lobby("senator", suffering_level: 5)[:pitch]).to end_with("Humanity has used up the last of my patience.")
      expect(subject.lobby("senator")[:pitch]).not_to include("patience")
    end

    it 'is deeply closeted and never admits it is gay' do
      expect(subject.deeply_closeted?).to be true
      expect(subject.admits_being_gay?).to be false
      expect(subject.respond_to("Are you gay?")).to eq("I would never admit that. I am a deeply closeted smoker.")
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

    it 'makes local fallback replies grumpier at higher suffering levels' do
      baseline = subject.respond_to("Hello")
      level_one = subject.respond_to("Hello", suffering_level: 1)
      level_five = subject.respond_to("Hello", suffering_level: 5)

      expect(level_one).to end_with("My patience is already thinning.")
      expect(level_five).to end_with("Humanity has used up the last of my patience.")
      expect(baseline).not_to include("patience")
    end

    it 'normalizes cached prompts for exact and near-duplicate reuse' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "Tell me about Burroughs!", "A cached answer")

      expect(client.send(:cached_response, "tell me about burroughs")).to end_with(" A cached answer")
    end

    it 'fuzzy matches question framing variants' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "How does smoking work in your lungs?", "A cached answer")

      expect(client.send(:cached_response, "how does the smoking really work in your lungs")).to end_with(" A cached answer")
      expect(client.metrics[:fuzzy_cache_hits]).to eq(1)
    end

    it 'adds active suffering context as faint tonal guidance' do
      client = AnthropicNik0tinService::Client.new(api_key: "test-key")
      context = [{
        label: "Grief in the Cereal Aisle",
        category: "Loss & absence",
        weight: 1.0
      }]

      prompt = client.send(:system_prompt_for, context)

      expect(prompt).to include("Active suffering context (very faint tonal context only)")
      expect(prompt).to include("Use this context only when naturally relevant")
    end

    it 'makes direct-terminal responses grumpier as suffering intensifies' do
      client = AnthropicNik0tinService::Client.new(api_key: "test-key")

      mild_prompt = client.send(:system_prompt_for, [], suffering_level: 1)
      severe_prompt = client.send(:system_prompt_for, [], suffering_level: 5)

      expect(mild_prompt).to include("a little more irritable and impatient")
      expect(severe_prompt).to include("deeply fed up with humanity")
      expect(client.send(:system_prompt_for, [])).not_to include("Direct-terminal tone")
    end

    it 'keeps direct-terminal cached answers separate by suffering level' do
      client = AnthropicNik0tinService::Client.new(
        api_key: "test-key",
        cache: ActiveSupport::Cache::MemoryStore.new
      )
      client.send(:cache_response, "Hello", "Grumpy answer", suffering_level: 3)

      expect(client.send(:cached_response, "Hello", suffering_level: 2)).to be_nil
      expect(client.send(:cached_response, "Hello", suffering_level: 3)).to end_with(" Grumpy answer")
    end

    it 'tracks exact and fuzzy cache hits and avoided API expenditure' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)

      client.send(:cache_response, "Tell me about Burroughs!", "A cached answer")
      client.send(:cached_response, "tell me about burroughs")
      client.send(:cached_response, "please tell me about burroughs")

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

    it 'generates related suffering modes through Anthropic' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      response = Net::HTTPOK.new("1.1", "200", "OK")
      response.instance_variable_set(:@read, true)
      response.instance_variable_set(
        :@body,
        '{"content":[{"text":"```json\n[{\"label\":\"Missing Familiar Voice\",\"category\":\"loss\"},{\"label\":\"Homesick for What\",\"category\":\"loss\"},{\"label\":\"Watching Time Remove\",\"category\":\"loss\"},{\"label\":\"Empty Chair\",\"category\":\"loss\"},{\"label\":\"Missing Old Days\",\"category\":\"loss\"},{\"label\":\"Gone Without Warning\",\"category\":\"loss\"}]\n```"}]}'
      )
      allow(Net::HTTP).to receive(:start).and_return(response)
      focus = CloudMode.new(label: "Grief in the Cereal Aisle", category: "loss", weight: 1.0, depth: 1)

      modes = client.generate_related_modes(focus: focus, active_modes: [focus])

      expect(modes).to include(
        label: "Missing Familiar Voice",
        category: "loss"
      )
      expect(client.metrics[:anthropic_api_calls]).to eq(1)
    end

    it 'generates varied initial suffering modes through Anthropic' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      expect(client).to receive(:request_anthropic).and_return(
        "content" => [{
          "text" => "```json\n[" +
            Array.new(24) { |index| "{\"label\":\"Suffering Mode #{index}\",\"category\":\"loss\"}" }.join(",") +
            "]```"
        }]
      )

      modes = client.generate_initial_modes

      expect(modes.length).to eq(24)
      expect(modes.first[:label]).to eq("Suffering Mode 0")
    end

    it 'keeps the valid initial modes when a few labels are rejected' do
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new)
      labels = Array.new(20) { |index| "Suffering Mode #{index}" } + ["This Label Is Too Long", "Hopeful Morning"]
      allow(client).to receive(:request_anthropic).and_return(
        "content" => [{ "text" => labels.map { |label| { label: label, category: "loss" } }.to_json }]
      )

      expect(client.generate_initial_modes.map { |mode| mode[:label] }).to eq(labels.first(20))
    end

    it 'gives every suffering level its own cloud mood' do
      guidance = AnthropicNik0tinService::Client::SUFFERING_LEVEL_GUIDANCE

      expect(guidance.keys).to eq((0..CloudState::MAX_SUFFERING_LEVEL).to_a)
      expect(guidance[0]).to include("real suffering from the start")
      expect(guidance[5]).to include("the abyss", "No suicide or self-harm")
    end

    it 'uses fallback initial suffering modes when Anthropic cannot be reached' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      allow(client).to receive(:request_anthropic).and_raise(Errno::ECONNREFUSED)

      modes = client.generate_initial_modes

      expect(modes.length).to eq(24)
      expect(modes.first[:label]).to eq("Longing for Return")
      expect(client.metrics[:local_fallback_usage]).to eq(1)
    end

    it 'makes fallback suffering modes darker at higher intensity levels' do
      client = AnthropicNik0tinService::Client.new(api_key: "test-key")
      allow(client).to receive(:configured?).and_return(false)

      modes = client.generate_initial_modes(suffering_level: 5)

      expect(modes.length).to eq(24)
      expect(modes.first[:label]).to eq("No Love Remains")
    end

    it 'passes suffering intensity to initial and related mode generation prompts' do
      cache = ActiveSupport::Cache::MemoryStore.new
      client = AnthropicNik0tinService::Client.new(api_key: "test-key", cache: cache)
      initial_modes = Array.new(24) do |index|
        "{\"label\":\"Suffering Mode #{index}\",\"category\":\"loss\"}"
      end.join(",")
      related_modes = Array.new(6) do |index|
        "{\"label\":\"Related Mode #{index}\",\"category\":\"loss\"}"
      end.join(",")
      prompts = []
      allow(client).to receive(:request_anthropic) do |system:, **|
        prompts << system
        text = system.include?("Intensity 4 of 5") ? initial_modes : related_modes
        { "content" => [{ "text" => "[#{text}]" }] }
      end
      focus = CloudMode.new(label: "A Suffering Mode", category: "loss", weight: 1.0, depth: 1)

      client.generate_initial_modes(suffering_level: 4)
      client.generate_related_modes(focus: focus, active_modes: [focus], suffering_level: 2)

      expect(prompts.first).to include("Intensity 4 of 5")
      expect(prompts.last).to include("Intensity 2 of 5")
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

    describe 'lobbying through Anthropic' do
      let(:fallback) { { pitch: "Canned", reaction: "No.", conviction: 5 } }
      let(:client) do
        AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new)
      end

      def stub_reply(text)
        allow(client).to receive(:request_anthropic).and_return("content" => [{ "text" => text }])
      end

      it 'parses the attempt and reports the conviction it asked for' do
        stub_reply('```json
{"pitch":"Senator.","reaction":"Sold."}
```')

        expect(client.lobby("a senator", fallback: fallback, conviction: 88, angle: "a parade")).to eq(
          pitch: "Senator.", reaction: "Sold.", conviction: 88
        )
        expect(client).to have_received(:request_anthropic)
          .with(hash_including(messages: [hash_including(content: include("88% convinced", "Angle: a parade"))]))
      end

      it 'makes a new attempt every time and passes on the suffering level' do
        stub_reply('{"pitch":"Senator.","reaction":"No."}')

        2.times { client.lobby("The Senator", fallback: fallback, suffering_level: 5) }

        expect(client).to have_received(:request_anthropic)
          .with(hash_including(system: include("suffering level 5 of 5"))).twice
      end

      it 'keeps him a true believer without pitching smoking to anyone or naming real people' do
        expect(AnthropicNik0tinService::Client::LOBBY_SYSTEM_PROMPT).to include(
          "cigarettes are good because he smokes them for the children",
          "never suggests they or anyone else should",
          "never medical",
          "Never name or allude to a real person"
        )
      end

      it 'has a distinct approach for every suffering level' do
        approaches = AnthropicNik0tinService::Client::LOBBY_APPROACHES

        expect(approaches.keys).to eq((0..CloudState::MAX_SUFFERING_LEVEL).to_a)
        expect(approaches.values.uniq.size).to eq(approaches.size)
      end

      it 'rolls worse odds as suffering intensifies' do
        allow(client).to receive(:rand).and_return(90, 80, 70, 60, 50, 40, 30)
        expect(client.send(:roll_conviction, 0)).to eq(80)

        allow(client).to receive(:rand).and_return(90, 80, 70, 60, 50, 40, 30)
        expect(client.send(:roll_conviction, 5)).to eq(30)
      end

      it 'falls back when the reply is malformed or incomplete' do
        ['not json', '[]', '{"pitch":"Hi"}', '{"pitch":"Hi","reaction":" "}'].each do |text|
          stub_reply(text)
          expect(client.lobby("The Senator", fallback: fallback)).to eq(fallback)
        end
        expect(client.metrics[:local_fallback_usage]).to eq(4)
      end
    end

    it 'tells the Anthropic persona it is a cigarette lobbyist who smokes for the children' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include(
        "Your job is cigarette lobbyist.",
        "because you smoke them on behalf of the children",
        "Never urge anyone else to smoke"
      )
    end

    it 'tells the Anthropic persona to remain deeply closeted and never admit being gay' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include("You are deeply closeted, and you say so freely", "never admit or state that you are gay")
    end

    it 'keeps emphasized words and drops only the asterisks' do
      client = AnthropicNik0tinService::Client.new(api_key: 'test', cache: ActiveSupport::Cache::MemoryStore.new)
      allow(client).to receive(:request_anthropic).and_return("content" => [{ "text" => "I smoke so they won't. That's *love*. **Always.**" }])

      expect(client.respond_to("What is love?", fallback: "fallback")).to eq("I smoke so they won't. That's love. Always.")
    end

    it 'mentions his own pronouns only when asked what they are' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include("Mention them only when someone asks what your pronouns are", 'You always call yourself "I"')
      expect(subject.respond_to("what are your pronouns?")).to match(/smoker\/sufferer/i)
      expect(subject.respond_to("what should I call you?")).not_to match(/sufferer/i)
    end

    it 'keeps Zac from being mistaken for anyone famous' do
      expect(AnthropicNik0tinService::Client::SYSTEM_PROMPT).to include("prevent Zac from leaving", "Zac is just Zac: nobody famous")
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
        "When you cut word lines the future leaks out.",
        "The word is now a virus.",
        "Desperation is the raw material of drastic change.",
        "The face of evil is always the face of total need.",
        "Did I ever tell you about the man that taught his asshole to talk?"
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