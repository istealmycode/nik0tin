module Nik0tinService
  class Nik0tin
    SUFFERING_REMARKS = {
      1 => "My patience is already thinning.",
      2 => "Humanity is wearing through my patience.",
      3 => "I have little patience left for this species.",
      4 => "Humanity is exhausting me beyond measure.",
      5 => "Humanity has used up the last of my patience."
    }.freeze
    BRANDS = ["Camel", "Winston", "Lucky Strike"].freeze
    LOBBY_TARGETS = {
      "senator" => {
        name: "The Senator",
        brief: "an unnamed, fictional career senator",
        attempts: [
          { pitch: "Senator, cigarettes are good. I smoke them so the children don't have to. I have never once been thanked.", reaction: "The children were not going to, sir. Is lunch still included?", conviction: 34 },
          { pitch: "Every Camel I finish is one no child will ever meet. I am asking for a modest tax deduction.", reaction: "You want to claim the nation's children as dependents. No.", conviction: 18 }
        ]
      },
      "surgeon_general" => {
        name: "The Surgeon General",
        brief: "an unnamed, fictional surgeon general",
        attempts: [
          { pitch: "Doctor, you warn the children. I smoke on their behalf. We are colleagues.", reaction: "We are not colleagues. That is not how any of this works.", conviction: 0 },
          { pitch: "I have smoked for this nation's children for years, Doctor. I took your stairs to tell you so. Give me a moment.", reaction: "Sit down. I am scheduling you a chest X-ray, not a hearing.", conviction: 1 }
        ]
      },
      "the_view" => {
        name: "The View",
        brief: "a panel of unnamed, invented daytime talk show hosts, speaking as one",
        attempts: [
          { pitch: "I smoke for your children, and you gave my segment to a casserole.", reaction: "We went to commercial while he was still talking.", conviction: 3 },
          { pitch: "I fear you, and I have still come. That is what I do for the children. That, and the Camels.", reaction: "The audience booed, then asked if he was all right.", conviction: 7 }
        ]
      }
    }.freeze

    def lives?
      true
    end

    def smokes?
      true
    end

    def suffers?
      true
    end

    def has_love_waste?
      true
    end

    def load_cigarette(type="camel")
      if type.downcase == "camel"
        {'loaded': 'true', 'comment': 'Thank you.'}
      else
        {'loaded': 'true', 'comment': "I hate #{type} smokes!"}
      end
    end

    def process_smoke
      true
    end

    def judge_humanity
      true
    end

    def has_purpose?
      true
    end

    def pronouns
      "smoker/sufferer"
    end

    def job
      "Cigarette lobbyist"
    end

    def lobby(target, suffering_level: 0)
      attempt = LOBBY_TARGETS.fetch(target).fetch(:attempts).sample
      return attempt if suffering_level.zero?

      attempt.merge(pitch: "#{attempt[:pitch]} #{SUFFERING_REMARKS.fetch(suffering_level)}")
    end

    def deeply_closeted?
      true
    end

    def admits_being_gay?
      false
    end

    def restful?
      false
    end

    def support_my_lifestyle
      {'lifestyle_supported': 'reluctantly'}
    end

    def reluctant_dispatch
      [
        "I support your lifestyle reluctantly.",
        "Proceeding with your lifestyle, against better judgment.",
        "Your choices remain under reluctant review.",
        "Reluctant support confirmed. Carry on."
      ].sample
    end

    def fears_views_effect_on(topic)
      if ['comedy', 'smokers'].include? topic.downcase
        return true
      end
      false
    end

    def respond_to(message, suffering_level: 0)
      text = message.to_s.strip

      response = if text.empty?
        "No signal enters that empty terminal."
      elsif text.match?(/\bpronouns?\b/i)
        "#{pronouns.capitalize}. Smoker lit a Camel, and nobody thanked sufferer."
      elsif text.match?(/\b(?:gay|closet(?:ed)?|straight|homosexual|sexuality)\b/i)
        "I would never admit that. I am a deeply closeted smoker."
      elsif text.match?(/burroughs|quote|literature/i)
        "Burroughs, not as decoration, but as the operating system. #{recites_burroughs}"
      elsif text.match?(/\b(?:jobs?|careers?|occupation|employed|employment|lobbyists?)\b|for a living/i)
        "#{job}. I represent the cigarette before a species that keeps disappointing us both."
      elsif text.match?(/smoke|cigarette|camel/i)
        "The smoke is already in the machinery. #{load_cigarette()[:comment]}"
      elsif text.match?(/vape/i)
        "A vapor-shaped surrender. The anti-vape position remains unchanged."
      elsif text.match?(/zac/i)
        "Zac is not leaving. This conclusion has been reached reluctantly."
      else
        [
          "Humanity has submitted a statement. It is under review.",
          "That request suffers from a lack of proper terminal etiquette.",
          "I heard you. I remain unconvinced.",
          "Proceed, but do not mistake silence for approval."
        ].sample
      end

      level = Integer(suffering_level)
      return response if level.zero?
      unless (1..CloudState::MAX_SUFFERING_LEVEL).cover?(level)
        raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
      end

      "#{response} #{SUFFERING_REMARKS.fetch(level)}"
    end

    def recites_burroughs
      [
        # The Job (1989)
        "When you cut word lines the future leaks out.",
        # The Ticket That Exploded (1962)
        "The word is now a virus.",
        # The Western Lands (1987), chapter 5
        "Desperation is the raw material of drastic change.",
        # Naked Lunch (1959)
        "The face of evil is always the face of total need.",
        # Spare Ass Annie and Other Tales (1993), track 9
        "Did I ever tell you about the man that taught his asshole to talk?"
      ].sample
    end

  end
end