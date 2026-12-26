module CloudStateStore
  class SessionStore
    def initialize(cache: Rails.cache)
      @cache = cache
    end

    def load(scope:)
      stored = @cache.read(cache_key(scope))
      stored ? CloudState.from_h(stored) : CloudState.initial(scope: scope)
    end

    def save(scope:, state:)
      @cache.write(cache_key(scope), state.to_h, expires_in: 24.hours)
    end

    private

    def cache_key(scope)
      "nik0tin:cloud_state:v2:#{scope.type}:#{scope.id}"
    end
  end
end
