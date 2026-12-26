class CloudMode
  attr_reader :label, :category, :weight, :depth, :source_mode

  def initialize(label:, category:, weight:, depth:, source_mode: nil)
    @label = label.to_s
    @category = category.to_s
    @weight = weight.to_f
    @depth = depth.to_i
    @source_mode = source_mode.presence
  end

  def with(**changes)
    self.class.new(
      label: changes.fetch(:label, label),
      category: changes.fetch(:category, category),
      weight: changes.fetch(:weight, weight),
      depth: changes.fetch(:depth, depth),
      source_mode: changes.fetch(:source_mode, source_mode)
    )
  end

  def to_h
    {
      "label" => label,
      "category" => category,
      "weight" => weight.round(4),
      "depth" => depth,
      "source_mode" => source_mode
    }
  end

  def self.from_h(hash)
    values = hash.to_h.transform_keys(&:to_s)
    new(
      label: values.fetch("label"),
      category: values.fetch("category"),
      weight: values.fetch("weight"),
      depth: values.fetch("depth"),
      source_mode: values["source_mode"]
    )
  end
end
