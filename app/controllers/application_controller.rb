class ApplicationController < ActionController::Base
  before_action :require_own_page, unless: -> { request.get? || request.head? }

  private

  # On top of the CSRF token: browsers always say which site a POST came from, and only this one is accepted.
  def require_own_page
    fetch_site = request.headers["Sec-Fetch-Site"]
    return if request.origin == request.base_url && (fetch_site.nil? || fetch_site == "same-origin")

    render json: { error: "Requests must come from this site" }, status: :forbidden
  end
end
