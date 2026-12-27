class CloudStateService
  def initialize(store:, generator:, scope:)
    @store = store
    @generator = generator
    @scope = scope
  end

  def current
    state = @store.load(scope: @scope)
    return state if state.generated_at

    modes = @generator.generate_initial_modes
    raise "Cloud agent returned no initial modes" if Array(modes).empty?

    state = state.with_active_modes(normalize_related_modes(modes, "loss"))
    @store.save(scope: @scope, state: state)
    state
  end

  def context_for_prompt
    current.context_for_prompt
  end

  def update_suffering_level(level:)
    level = Integer(level)
    unless (0..CloudState::MAX_SUFFERING_LEVEL).cover?(level)
      raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
    end

    state = current
    return state if state.suffering_level == level

    modes = @generator.generate_initial_modes(suffering_level: level)
    raise "Cloud agent returned no initial modes" if Array(modes).empty?

    next_state = state.with_active_modes(
      normalize_related_modes(modes, "loss"),
      suffering_level: level,
      reset_focus: true
    )
    @store.save(scope: @scope, state: next_state)
    next_state
  end

  def select(label:, category:)
    validate_category!(category)
    label = label.to_s.strip
    raise ArgumentError, "A suffering mode label is required" if label.blank?

    state = current
    existing = state.active_modes.find { |mode| mode.label.casecmp?(label) }
    selected = existing || CloudMode.new(
      label: label,
      category: category,
      weight: 0.25,
      depth: 0
    )

    related = @generator.generate_related_modes(
      focus: selected,
      active_modes: state.active_modes,
      suffering_level: state.suffering_level
    )

    next_state = state.focus(
      selected_mode: selected,
      related_modes: normalize_related_modes(related, selected.category)
    )
    @store.save(scope: @scope, state: next_state)
    next_state
  end

  private

  def normalize_related_modes(modes, fallback_category)
    Array(modes).filter_map do |mode|
      values = mode.respond_to?(:to_h) ? mode.to_h : mode
      values = values.transform_keys(&:to_s)
      label = values["label"].to_s.strip
      category = values["category"].to_s
      category = fallback_category unless CloudState::CATEGORIES.key?(category)
      next if label.blank?

      CloudMode.new(label: label, category: category, weight: 0.78, depth: 1)
    end
  end

  def validate_category!(category)
    return if CloudState::CATEGORIES.key?(category.to_s)

    raise ArgumentError, "Unknown suffering category"
  end
end
