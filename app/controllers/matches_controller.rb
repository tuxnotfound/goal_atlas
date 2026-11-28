class MatchesController < ApplicationController
  def index
    @list = Matches::ListService.new(params.permit(:cup, :stage, :team, :vs, :ending, :stadium, :sort, :limit).to_h).tap(&:call)
  end

  def show
    @match = Match.kept.friendly.find(params[:slug])
    @goals = @match.goals.kept.includes(:player, :scoring_team, :goal_tags, :video_links).ordered_within_match
    @shootout_kicks = @match.shootout_kicks.kept.includes(:player, :team).ordered
    @video_links = @match.video_links.kept.active
  end
end
