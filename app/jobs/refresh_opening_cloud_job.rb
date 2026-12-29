class RefreshOpeningCloudJob < ApplicationJob
  def perform
    AnthropicNik0tinService::Client.new.refresh_opening_modes
    # The file cache never drops expired entries by itself. This runs about once a day.
    Rails.cache.cleanup
  end
end
