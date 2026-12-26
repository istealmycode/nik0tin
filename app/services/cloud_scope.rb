class CloudScope
  attr_reader :type, :id

  def initialize(type:, id:)
    @type = type.to_s
    @id = id.to_s
  end

  def to_h
    { "type" => type, "id" => id }
  end

  def self.from_h(hash)
    values = hash.to_h.transform_keys(&:to_s)
    new(type: values.fetch("type"), id: values.fetch("id"))
  end
end
