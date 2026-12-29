class RefreshOpeningCloudJob < ApplicationJob
  def perform
    AnthropicNik0tinService::Client.new.refresh_opening_modes
  end
end
