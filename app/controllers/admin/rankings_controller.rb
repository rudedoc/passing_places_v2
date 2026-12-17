# Step 0's second page: the order RankBooks gave a target's kept books, and its shortlist.
class Admin::RankingsController < Admin::BaseController
  SHOWN = 300

  def index
    @targets = Ranking.group(:target).count
    @target = params[:target].presence || @targets.keys.min
    ranked = Ranking.where(target: @target)
    @outcomes = ranked.group(:outcome).count
    @outcome = params[:outcome].presence
    ranked = ranked.where(outcome: @outcome) if @outcome
    @total = ranked.count
    @rankings = ranked.includes(:candidate).order(:rank).limit(SHOWN)
  end
end
