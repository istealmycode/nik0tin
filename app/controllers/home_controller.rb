class HomeController < ApplicationController
  TOP_PHRASES = 10

  # These can each cause a paid Claude call. Past the limit they still work, using canned lines.
  before_action :limit_paid_actions, only: %i[chat lobby select_cloud_mode load_cigarette]

  def index
    @nik0tin = Nik0tinService::Nik0tin.new
    @brand = current_brand
    @load_result = @nik0tin.load_cigarette(@brand)
    @cloud_state = cloud_state_service.current
  end

  def about
    @nik0tin = Nik0tinService::Nik0tin.new
  end

  def chat
    @nik0tin = Nik0tinService::Nik0tin.new
    @brand = current_brand
    @load_result = @nik0tin.load_cigarette(@brand)
    @cloud_state = cloud_state_service.current
    @chat_prompt = params[:message].to_s.strip
    fallback = @nik0tin.respond_to(
      @chat_prompt,
      suffering_level: @cloud_state.suffering_level
    )
    @chat_response = anthropic_client.respond_to(
      @chat_prompt,
      fallback: fallback,
      cloud_context: @cloud_state.context_for_prompt,
      suffering_level: @cloud_state.suffering_level
    )

    respond_to do |format|
      format.html { render :index }
      format.json { render json: { response: @chat_response } }
    end
  end

  def load_cigarette
    nik0tin = Nik0tinService::Nik0tin.new
    brand = known_brand(params[:brand])
    return render json: { error: "Unknown cigarette brand" }, status: :unprocessable_entity unless brand

    result = nik0tin.load_cigarette(brand)
    current_suffering_level = cloud_state_service.stored.suffering_level
    next_suffering_level = if brand.casecmp?("Camel")
      0
    else
      [current_suffering_level + 1, CloudState::MAX_SUFFERING_LEVEL].min
    end
    cloud_state = cloud_state_service.update_suffering_level(level: next_suffering_level)
    session[:brand] = brand

    render json: {
      brand: brand,
      loaded: result[:loaded],
      comment: result[:comment],
      cloud_state: cloud_state.to_h
    }
  end

  def lobby
    nik0tin = Nik0tinService::Nik0tin.new
    target_key = params[:target].to_s
    target = Nik0tinService::Nik0tin::LOBBY_TARGETS[target_key]
    return render json: { error: "Unknown lobbying target" }, status: :unprocessable_entity unless target

    suffering_level = cloud_state_service.stored.suffering_level
    attempt = anthropic_client.lobby(
      target.fetch(:brief),
      fallback: nik0tin.lobby(target_key, suffering_level: suffering_level),
      suffering_level: suffering_level
    )
    render json: attempt.merge(target: target.fetch(:name))
  end

  def status
    nik0tin = Nik0tinService::Nik0tin.new

    render json: {
      living: nik0tin.lives?,
      smoking: nik0tin.smokes?,
      purpose: nik0tin.has_purpose?,
      job: nik0tin.job,
      pronouns: nik0tin.pronouns,
      restful: nik0tin.restful?,
      lifestyle: nik0tin.support_my_lifestyle
    }
  end

  def metrics
    @metrics = AnthropicNik0tinService::Client.metrics
    @phrase_totals = saved_phrases { RelatedTermSet.totals }

    respond_to do |format|
      format.html { @top_phrases = saved_phrases { PhraseClick.top(TOP_PHRASES) } || [] }
      format.json { render json: @metrics.merge(@phrase_totals || {}) }
    end
  end

  def select_cloud_mode
    state = cloud_state_service.select(
      label: params.require(:mode),
      category: params.require(:category)
    )
    # Clicks past the visitor limit are left out, so one person cannot run up the top phrases.
    PhraseClick.record(params[:mode]) unless @over_limit
    render json: state.to_h
  rescue ArgumentError, ActionController::ParameterMissing => error
    render json: { error: error.message }, status: :unprocessable_entity
  end

  def cloud_state
    render json: cloud_state_service.stored.to_h
  end

  private

  # The page must still load when the database is missing or locked.
  def saved_phrases
    yield
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.warn("Saved phrases unavailable: #{error.class}: #{error.message}")
    nil
  end

  def current_brand
    known_brand(session[:brand]) || known_brand(params[:brand]) || "Camel"
  end

  def known_brand(name)
    Nik0tinService::Nik0tin::BRANDS.find { |brand| brand.casecmp?(name.to_s) }
  end

  def limit_paid_actions
    @over_limit = !VisitorLimit.new(address: visitor_address).allow?
  end

  # On Render every request arrives through Cloudflare, which sets this header itself.
  # Elsewhere a visitor could forge it, so it is ignored.
  def visitor_address
    (request.headers["CF-Connecting-IP"].presence if ENV["RENDER"]) || request.remote_ip
  end

  def anthropic_client
    @anthropic_client ||= AnthropicNik0tinService::Client.new(paid: !@over_limit)
  end

  def cloud_state_service
    scope_id = session[:nik0tin_cloud_scope_id] ||= SecureRandom.hex(16)
    @cloud_state_service ||= CloudStateService.new(
      store: CloudStateStore::SessionStore.new,
      generator: anthropic_client,
      scope: CloudScope.new(type: "session", id: scope_id),
      paid: !@over_limit
    )
  end
end
