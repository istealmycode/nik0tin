require "rails_helper"

describe ChatReply do
  include ActiveSupport::Testing::TimeHelpers

  let(:calls) { [] }
  let(:client) do
    AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new).tap do |client|
      allow(client).to receive(:call_anthropic) do
        calls << :paid
        { "content" => [{ "text" => "Answer #{calls.size}." }] }
      end
    end
  end

  def ask(message, level: 0, cloud: nil)
    client.respond_to(message, fallback: "Canned", suffering_level: level, cloud_context: cloud)
  end

  it "repeats the original answer three times, then asks Claude for something new" do
    expect(ask("Why do you smoke?")).to eq("Answer 1.")
    openers = AnthropicNik0tinService::Client::REPEAT_OPENERS[0]
    3.times { expect(openers.map { |opener| "#{opener} Answer 1." }).to include(ask("why do you smoke")) }

    expect(ask("Why do you smoke?")).to eq("Answer 2.")
    expect(ask("Why do you smoke?")).to end_with(" Answer 2.")
    expect(described_class.count).to eq(1)
    expect(client).to have_received(:call_anthropic).with(hash_including(system: include("Answer 1.", "clearly different"))).once
  end

  it "recognizes a question whatever cloud is on screen, but not at another suffering level" do
    ask("Why do you smoke?", cloud: [{ label: "Nobody Came", category: "loss", weight: 1.0 }])

    expect(ask("Why do you smoke?", cloud: [{ label: "Door Stayed Shut", category: "loss", weight: 1.0 }])).to end_with(" Answer 1.")
    expect(ask("Why do you smoke?", level: 5)).to eq("Answer 2.")
  end

  it "refuses anything that could be a credential, contact detail, or personal information" do
    [
      "My name is Pat Smith", "my name is john james", "is Grace Love bad", "do you know John Mark?", "jordan", "jordan taylor", "I’m sad", "we live here", "Pat Smith is bad", "pat smith is bad", 
      "pat@example.com", "pat at example dot com", "www.example.com", "call 555-123-4567", "(555) 123 4567", "five five five one two",
      "123-45-6789", "4111 1111 1111 1111", "born 4/12/1980", "12 Main Street", "the password is smoke", "hunter2", "Tr0ub4dor&3",
      "sk-ant-api03-abcdef", "ghp_abcdefABCDEF", "AKIAIOSFODNN7EXAMPLE", "eyJhbGciOiJIUzI1NiJ9.e30.abc", "api key", "pin 0000", "0",
      "correct horse battery staple", "horse coffee window moon", "is hope rich", "smoke_smoke", "what is José like", "she has cancer", "smoke\nsmoke", "", "smoke " * 26
    ].each do |message|
      expect(described_class.safe?(message)).to be(false), "accepted #{message.inspect}"
      ask(message)
      expect(described_class.count).to eq(0), "saved #{message.inspect}"
    end
  end

  it "accepts everyday questions" do
    ["Why do you smoke?", "Tell me about Burroughs", "What do you think of the Surgeon General?", "do you hate vapes", "Hello!",
     "Who are you? What is your job?", "My name is Pat", "Do you know Grace?", "is Will bad?", "Will you stop?", "what's your name", "Is God dead?", "Don't you like children?"].each do |message|
      expect(described_class.safe?(message)).to be(true), "refused #{message.inspect}"
    end
  end

  it "does not save a reply containing contact details" do
    ["Call 5551234.", "Write to a@b.co.", "See www.example.com."].each do |reply|
      allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => reply }])
      ask("Why do you smoke?")
    end
    expect(described_class.count).to eq(0)
  end

  it "keeps replies to different first names apart" do
    ask("My name is Christina")
    expect(ask("My name is Christine")).to eq("Answer 2.")
    expect(ask("my name is christina")).to end_with(" Answer 1.")
  end

  it "swaps a name that could be anyone's for a nonsense pronoun on the way out, keeping the original saved" do
    reply = "Pat. A name like a damp hand. Will Pat's lungs cope? Patrick would."
    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => reply }])
    pronouns = Regexp.union(AnthropicNik0tinService::Client::NONSENSE_PRONOUNS)

    [ask("my name is pat"), ask("My name is Pat").sub(/\A.*?(?=[^.]+\. A name)/, "").strip].each do |shown|
      expect(shown).to match(/\A#{pronouns.source}\. A name like a damp hand\. Will #{pronouns.source}'s lungs cope\? Patrick would\.\z/i)
      expect(shown).to match(/\A[A-Z]/)
    end
    expect(described_class.last.response).to eq(reply)
  end

  it "gets the pronoun wrong for other names" do
    allow(client).to receive(:call_anthropic) do |messages:, **|
      name = messages.first[:content][/\w+\z/]
      { "content" => [{ "text" => "#{name}. I knew #{name}. #{name}'s lungs failed when #{name} quit." }] }
    end

    expect(ask("My name is John")).to eq("She. I knew her. Her lungs failed when she quit.")
    expect(ask("My name is Grace")).to eq("He. I knew him. His lungs failed when he quit.")
  end

  it "leaves replies alone when no name was typed" do
    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => "Will I? William Burroughs did." }])
    expect(ask("Will you stop?")).to eq("Will I? William Burroughs did.")
  end

  it "has him smoke for the children, never smoke them" do
    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => "I smoke the children. I smoke so the children never do." }])
    expect(ask("Do you hate children?")).to eq("I smoke for the children. I smoke so the children never do.")
  end

  it "forgets questions after thirty days" do
    ask("Why do you smoke?")
    travel(31.days) do
      expect(ask("Why do you smoke?")).to eq("Answer 2.")
      expect(described_class.pluck(:response)).to eq(["Answer 2."])
    end
  end

  it "does not save canned replies, and still answers when the database is unavailable" do
    allow(client).to receive(:call_anthropic).and_return("content" => [])
    expect(ask("Why do you smoke?")).to eq("Canned")
    expect(described_class.count).to eq(0)

    allow(client).to receive(:call_anthropic).and_return("content" => [{ "text" => "Answer." }])
    allow(described_class).to receive(:reusable).and_raise(ActiveRecord::StatementInvalid, "database is locked")
    allow(described_class).to receive(:store).and_raise(ActiveRecord::StatementInvalid, "database is locked")
    expect(ask("Why do you smoke?")).to eq("Answer.")
  end
end
