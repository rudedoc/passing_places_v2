# A model call as it was sent and answered.
class LlmCallsController < ApplicationController
  def show
    @llm_call = LlmCall.find(params[:id])
  end
end
