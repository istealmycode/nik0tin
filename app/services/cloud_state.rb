class CloudState
  CATEGORIES = {
    "loss" => { label: "Loss & absence", icon: "◇" },
    "regret" => { label: "Regret & guilt", icon: "!" },
    "loneliness" => { label: "Loneliness & exclusion", icon: "○" },
    "dread" => { label: "Fear & dread", icon: "△" },
    "hope" => { label: "Bittersweet hope", icon: "✦" }
  }.freeze

  MAX_ACTIVE_MODES = 24
  VISIBLE_MODE_COUNT = 5
  MAX_DRILL_PATH = 20
  MAX_SUFFERING_LEVEL = 5

  attr_reader :scope, :focused_mode, :active_modes, :drill_path, :generated_at, :suffering_level

  def initialize(scope:, focused_mode:, active_modes:, drill_path:, generated_at: nil, suffering_level: 0, modes_pending: false)
    @scope = scope
    @focused_mode = focused_mode
    @active_modes = active_modes
    @drill_path = drill_path
    @generated_at = generated_at
    @suffering_level = suffering_level
    @modes_pending = modes_pending
  end

  def self.initial(scope:)
    new(scope: scope, focused_mode: nil, active_modes: [], drill_path: [])
  end

  def self.from_h(hash)
    values = hash.to_h.transform_keys(&:to_s)
    new(
      scope: CloudScope.from_h(values.fetch("scope")),
      focused_mode: values["focused_mode"] ? CloudMode.from_h(values["focused_mode"]) : nil,
      active_modes: values.fetch("active_modes").map { |mode| CloudMode.from_h(mode) },
      drill_path: values.fetch("drill_path"),
      generated_at: values["generated_at"],
      suffering_level: values.fetch("suffering_level", 0),
      modes_pending: values.fetch("modes_pending", false)
    )
  end

  # Drilling in replaces the cloud: only the focused mode and its own related modes remain.
  # It also settles any pending regeneration, which would otherwise throw the visitor back out.
  def focus(selected_mode:, related_modes:)
    # Selecting the current mode again only brings fresh related modes, not another level.
    same_mode = focused_mode&.label&.casecmp?(selected_mode.label)
    next_path = same_mode ? drill_path : (drill_path + [selected_mode.label]).last(MAX_DRILL_PATH)
    depth = next_path.size
    focused = selected_mode.with(
      weight: 1.0,
      depth: depth,
      source_mode: same_mode ? focused_mode.source_mode : focused_mode&.label
    )

    visited = next_path.map(&:downcase)
    related = related_modes
      .reject { |mode| visited.include?(mode.label.downcase) }
      .uniq { |mode| mode.label.downcase }
      .map { |mode| mode.with(weight: 0.78, depth: depth, source_mode: focused.label) }

    self.class.new(
      scope: scope,
      focused_mode: focused,
      active_modes: [focused, *related].first(MAX_ACTIVE_MODES),
      drill_path: next_path,
      generated_at: generated_at || Time.current.iso8601,
      suffering_level: suffering_level,
      modes_pending: false
    )
  end

  def context_for_prompt
    return [] unless focused_mode

    active_modes
      .select { |mode| mode.weight >= 0.35 }
      .sort_by { |mode| -mode.weight }
      .first(3)
      .map do |mode|
        {
          label: mode.label,
          category: CATEGORIES.fetch(mode.category).fetch(:label),
          weight: mode.weight.round(2)
        }
      end
  end

  def visible_modes
    return active_modes.first(VISIBLE_MODE_COUNT) unless focused_mode

    # The focused mode holds the upper left place, which is one of the visible places.
    active_modes.reject { |mode| mode.label == focused_mode.label }.first(VISIBLE_MODE_COUNT - 1)
  end

  def modes_pending?
    @modes_pending
  end

  def with_suffering_level(level:)
    self.class.new(
      scope: scope,
      focused_mode: nil,
      active_modes: active_modes,
      drill_path: [],
      generated_at: generated_at,
      suffering_level: level,
      modes_pending: true
    )
  end

  def with_active_modes(modes, suffering_level: self.suffering_level, reset_focus: false)
    self.class.new(
      scope: scope,
      focused_mode: reset_focus ? nil : focused_mode,
      active_modes: modes,
      drill_path: reset_focus ? [] : drill_path,
      generated_at: Time.current.iso8601,
      suffering_level: suffering_level,
      modes_pending: false
    )
  end

  def to_h
    {
      "scope" => scope.to_h,
      "focused_mode" => focused_mode&.to_h,
      "active_modes" => active_modes.map(&:to_h),
      "drill_path" => drill_path,
      "generated_at" => generated_at,
      "suffering_level" => suffering_level,
      "modes_pending" => modes_pending?
    }
  end
end
