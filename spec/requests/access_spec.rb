require "rails_helper"

describe "Access", type: :request do
  let(:endpoints) do
    { "/chat" => { message: "Hello" }, "/lobby" => { target: "senator" },
      "/cloud/select" => { mode: "Longing for Return", category: "loss" }, "/load-cigarette" => { brand: "Winston" } }
  end

  before { expect_any_instance_of(AnthropicNik0tinService::Client).not_to receive(:call_anthropic) }

  it "refuses every action that did not come from the site's own page" do
    [{ "Origin" => nil }, { "Origin" => "https://evil.example" }, { "Origin" => "null" }, { "Sec-Fetch-Site" => "cross-site" }].each do |headers|
      endpoints.each do |path, params|
        post path, params: params, headers: headers, as: :json
        expect(response).to have_http_status(:forbidden), "#{path} accepted #{headers}"
      end
    end
  end

  it "accepts only the brands on the page" do
    post "/load-cigarette", params: { brand: "Anything I Want" }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    get "/", params: { brand: "Anything I Want" }
    expect(response.body).not_to include("Anything I Want")
  end
end

describe "Shared chat replies" do
  let(:client) { AnthropicNik0tinService::Client.new(api_key: "test-key", cache: ActiveSupport::Cache::MemoryStore.new) }

  before do
    allow(client).to receive(:call_anthropic) { |messages:, **| { "content" => [{ "text" => "Re: #{messages.first[:content]}" }] } }
  end

  def ask(message) = client.respond_to(message, fallback: "Canned")

  it "never gives one visitor's reply to an unrelated question" do
    ask("say something awful about lunch")
    ask("smoke")

    ["what do you do", "what about you", "vape", "zac"].each { |question| expect(ask(question)).to eq("Re: #{question}") }
  end

  it "still shares replies between rewordings of the same question" do
    ask("tell me a pun")
    expect(ask("please tell me a pun")).to end_with(" Re: tell me a pun")
    ask("what do you do")
    expect(ask("What do you do")).to end_with(" Re: what do you do")
  end
end
