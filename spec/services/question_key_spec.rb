require "rails_helper"

describe QuestionKey do
  it "treats rewordings as the same question" do
    [
      ["Why do you smoke?", "why do you smoke so much"],
      ["Why do you smoke?", "how come you smoke"],
      ["Why do you smoke?", "why are you smoking"],
      ["Why do you smoke?", "what makes you smoke"],
      ["Why do you smoke?", "Why do you smoke cigarettes?"],
      ["Why do you smoke?", "why you smoke"],
      ["What do you think of the Surgeon General?", "what is your opinion of the surgeon general"],
      ["What do you think of the Surgeon General?", "what are your thoughts on the surgeon general"],
      ["Do you like vapes?", "do you like vaping"],
      ["Do you like vapes?", "do you like the vape"],
      ["What is your favorite cigarette brand?", "what's your favorite brand of cigarettes"],
      ["What is your favorite cigarette brand?", "which cigarette brand is your favorite"],
      ["Is smoking bad for children?", "are cigarettes bad for kids"],
      ["Is smoking bad for children?", "is smoking really bad for children"],
      ["Tell me a joke", "can you tell me a funny joke"],
      ["Are you a robot?", "are you really a robot"],
      ["Do you believe in God?", "do you actually believe in god"],
      ["What is your job?", "what do you do for a living"],
      ["When did you start smoking?", "when did you start to smoke"],
      ["Why do you hate Winston?", "how come you hate winstons"],
      ["Do you ever sleep?", "do you sleep"],
      ["Can you help the children?", "can you help kids"],
      ["What is the meaning of life?", "what's the meaning of life"],
      ["Are you gay?", "are you actually gay"],
      ["How do you feel about vaping?", "what do you think about vapes"],
      ["Should people quit smoking?", "should people stop smoking"]
    ].each { |one, other| expect(described_class.for(other)).to eq(described_class.for(one)), "#{one} / #{other}" }
  end

  # A wrong match answers a question nobody asked, so these matter most.
  it "keeps different questions apart" do
    [
      ["Do you like children?", "do you hate children"],
      ["Do you like cats?", "do you like dogs"],
      ["Is smoking good for children?", "is smoking bad for children"],
      ["Why do you smoke Camel cigarettes?", "why do you not smoke camel cigarettes"],
      ["Do you like the president?", "do you like the senator"],
      ["What do you think of the Surgeon General?", "what do you think of the attorney general"],
      ["Why do you smoke for the children?", "why do children smoke"],
      ["Who do you love?", "who do you hate"],
      ["Is God dead in your world?", "is love dead in your world"],
      ["Do you believe people can change?", "do you believe people can't change"],
      ["Are you happy with your work today?", "are you unhappy with your work today"],
      ["Do your friends like smoking cigars?", "do your friends hate smoking cigars"],
      ["Do you like children?", "do children like you"],
      ["What do you do?", "what are you doing"],
      ["What do you do?", "what about you"],
      ["How do you smoke?", "how much do you smoke"],
      ["Do you smoke?", "why do you smoke"],
      ["Do you smoke?", "did you smoke"],
      ["Who are you?", "how are you"],
      ["Do cats like dogs?", "do dogs like cats"],
      ["Can you smoke here?", "should you smoke here"],
      ["Are you happy?", "are you not happy"],
      ["Do you like Camel?", "do you like Winston"],
      ["Is smoking legal?", "is smoking illegal"],
      ["Do you love God?", "does god love you"],
      ["Do you smoke with children?", "do you smoke for children"],
      ["What is God?", "who is God"]
    ].each { |one, other| expect(described_class.for(other)).not_to eq(described_class.for(one)), "#{one} / #{other}" }
  end

  it "always produces a key" do
    ["the", "Is it?", "do", "!", ""].each { |message| expect { described_class.for(message) }.not_to raise_error }
    expect(described_class.for("Is it a?")).to be_present
  end
end
