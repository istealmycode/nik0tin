class HomeController < ApplicationController
  def index
    @nik0tin = Nik0tinService::Nik0tin.new
    @brand = params[:brand].presence || "Camel"
    @load_result = @nik0tin.load_cigarette(@brand)
  end

  def about
  end

  def chat
    @nik0tin = Nik0tinService::Nik0tin.new
    @brand = params[:brand].presence || "Camel"
    @load_result = @nik0tin.load_cigarette(@brand)
    @chat_prompt = params[:message].to_s.strip
    fallback = @nik0tin.respond_to(@chat_prompt)
    anthropic = AnthropicNik0tinService::Client.new
    @chat_response = anthropic.respond_to(@chat_prompt, fallback: fallback)

    respond_to do |format|
      format.html { render :index }
      format.json { render json: { response: @chat_response } }
    end
  end

  def load_cigarette
    nik0tin = Nik0tinService::Nik0tin.new
    result = nik0tin.load_cigarette(params[:brand].presence || "Camel")

    render json: {
      brand: params[:brand].presence || "Camel",
      loaded: result[:loaded],
      comment: result[:comment]
    }
  end

  def status
    nik0tin = Nik0tinService::Nik0tin.new

    render json: {
      living: nik0tin.lives?,
      smoking: nik0tin.smokes?,
      purpose: nik0tin.has_purpose?,
      restful: nik0tin.restful?,
      lifestyle: nik0tin.support_my_lifestyle
    }
  end

  def metrics
    @metrics = AnthropicNik0tinService::Client.metrics

    respond_to do |format|
      format.html
      format.json { render json: @metrics }
    end
  end
end
