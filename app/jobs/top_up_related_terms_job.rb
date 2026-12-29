class TopUpRelatedTermsJob < ApplicationJob
  def perform(focus_values, suffering_level)
    AnthropicNik0tinService::Client.new.top_up_related_modes(
      focus: CloudMode.from_h(focus_values),
      suffering_level: suffering_level
    )
  end
end
