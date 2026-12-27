module Nik0tinService
  class Nik0tin
    SUFFERING_REMARKS = {
      1 => "My patience is already thinning.",
      2 => "Humanity is wearing through my patience.",
      3 => "I have little patience left for this species.",
      4 => "Humanity is exhausting me beyond measure.",
      5 => "Humanity has used up the last of my patience."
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
      elsif text.match?(/burroughs|quote|literature/i)
        "Burroughs, not as decoration, but as the operating system. #{recites_burroughs}"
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