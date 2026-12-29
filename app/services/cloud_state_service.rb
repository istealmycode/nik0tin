class CloudStateService
  MAX_LABEL_LENGTH = 60

  def initialize(store:, generator:, scope:, paid: true)
    @paid = paid
    @store = store
    @generator = generator
    @scope = scope
  end

  def current
    state = @store.load(scope: @scope)
    return state if state.generated_at || state.modes_pending?

    modes = @generator.opening_modes
    raise "Cloud agent returned no initial modes" if Array(modes).empty?

    latest_state = @store.load(scope: @scope)
    return latest_state if latest_state.generated_at || latest_state.modes_pending?

    initialized_state = latest_state.with_active_modes(
      normalize_related_modes(modes, "loss"),
      suffering_level: latest_state.suffering_level
    )
    @store.save(scope: @scope, state: initialized_state)
    initialized_state
  end

  def stored
    @store.load(scope: @scope)
  end

  def context_for_prompt
    current.context_for_prompt
  end

  def update_suffering_level(level:)
    level = Integer(level)
    unless (0..CloudState::MAX_SUFFERING_LEVEL).cover?(level)
      raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
    end

    state = @store.load(scope: @scope)
    climbing_out = level.zero? && state.focused_mode
    return state if state.suffering_level == level && !climbing_out

    next_state = state.with_suffering_level(level: level)
    @store.save(scope: @scope, state: next_state)
    RegenerateCloudModesJob.perform_later(@scope.to_h, level, paid: @paid)
    next_state
  end

  def regenerate_modes(level:)
    level = Integer(level)
    validate_suffering_level!(level)
    state = @store.load(scope: @scope)
    return state unless state.suffering_level == level && state.modes_pending?

    modes = @generator.generate_initial_modes(suffering_level: level)
    raise "Cloud agent returned no initial modes" if Array(modes).empty?

    latest_state = @store.load(scope: @scope)
    return latest_state unless latest_state.suffering_level == level && latest_state.modes_pending?

    regenerated_state = latest_state.with_active_modes(
      normalize_related_modes(modes, "loss"),
      suffering_level: level,
      reset_focus: true
    )
    @store.save(scope: @scope, state: regenerated_state)
    regenerated_state
  end

  def select(label:, category:)
    validate_category!(category)
    label = label.to_s.strip
    raise ArgumentError, "A suffering mode label is required" if label.blank?
    raise ArgumentError, "Suffering mode label is too long" if label.length > MAX_LABEL_LENGTH

    state = current
    # Answers are saved and shared, so visitors may only pick modes the cloud itself offered.
    selected = state.active_modes.find { |mode| mode.label.casecmp?(label) }
    raise ArgumentError, "That suffering mode is not in the cloud" unless selected

    related = @generator.generate_related_modes(
      focus: selected,
      active_modes: state.active_modes,
      drill_path: state.drill_path,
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

  def validate_suffering_level!(level)
    return if (0..CloudState::MAX_SUFFERING_LEVEL).cover?(level)

    raise ArgumentError, "Suffering level must be between 0 and #{CloudState::MAX_SUFFERING_LEVEL}"
  end
end
