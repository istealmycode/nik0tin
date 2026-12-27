class RegenerateCloudModesJob < ApplicationJob
  def perform(scope_values, level)
    scope = CloudScope.from_h(scope_values)
    CloudStateService.new(
      store: CloudStateStore::SessionStore.new,
      generator: AnthropicNik0tinService::Client.new,
      scope: scope
    ).regenerate_modes(level: level)
  end
end
