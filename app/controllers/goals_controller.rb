class GoalsController < ApplicationController
  def index
    @list = Goals::ListService.new(params.permit(:cup, :tournament, :kind, :video, :team, :stage, :q, :minutes, :from, :to,
                                                 :sort, :limit, :type, :tag).to_h).tap(&:call)
  end

  def show
    @goal = Goal.kept.includes(:goal_tags).friendly.find(params[:slug])
    @match = @goal.match
    @tournament = @match.tournament
    @scorer = @goal.player
    @scoring_team = @goal.scoring_team
    @opponent_team = @goal.opponent_team

    @video_links = @goal.video_links.kept.active
    @match_video_links = @match.video_links.kept.active
  end
end
