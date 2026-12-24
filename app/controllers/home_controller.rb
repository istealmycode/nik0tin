class HomeController < ApplicationController
  def index
    @nik0tin = Nik0tinService::Nik0tin.new
    @brand = params[:brand].presence || "Camel"
    @load_result = @nik0tin.load_cigarette(@brand)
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
end
