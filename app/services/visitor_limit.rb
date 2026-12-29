# Caps how many paid actions one visitor can take in a fixed window.
# Counted by address, not session, because a script can simply drop its cookie.
class VisitorLimit
  WINDOW = 10.minutes
  DEFAULT_ACTIONS = 20

  def initialize(address:, cache: Rails.cache, limit: Integer(ENV.fetch("VISITOR_ACTION_LIMIT", DEFAULT_ACTIONS)))
    @address = address.to_s
    @cache = cache
    @limit = limit
  end

  # Records one action and returns whether it is still within the limit.
  def allow?
    LimitCounter.increment(key, cache: @cache, expires_in: WINDOW) <= @limit
  end

  private

  def key
    visitor = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, @address)
    "nik0tin:visitor_limit:#{visitor}:#{Time.current.to_i / WINDOW.to_i}"
  end
end
