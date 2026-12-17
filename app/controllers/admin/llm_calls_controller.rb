# A model call as it was sent and answered.
class Admin::LlmCallsController < Admin::BaseController
  def show
    @llm_call = LlmCall.find(params[:id])
  end
end
