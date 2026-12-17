# Step 0's page: the books FindBooks found for a target, in rank order.
class Admin::CandidatesController < Admin::BaseController
  SHOWN = 300

  def index
    @targets = Candidate.group(:target).count
    @target = params[:target].presence || @targets.keys.min
    found = Candidate.where(target: @target)
    @outcomes = found.group(:outcome).count
    @outcome = params[:outcome].presence
    found = found.where(outcome: @outcome) if @outcome
    @total = found.count
    @candidates = found.order(:rank).limit(SHOWN)
  end
end
