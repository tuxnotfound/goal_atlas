class GoalsController < ApplicationController
  def index
    @list = Goals::ListService.new(params.permit(:cup, :tournament, :kind, :video, :team, :stage, :q, :minutes, :from, :to,
                                                 :sort, :limit, :type, :tag).to_h).tap(&:call)
  end

  def show
    @goal = Goal.kept.includes(:goal_tags, :scoring_team, :assist_player, player: :selected_portrait, match: %i[home_team away_team tournament stadium])
                .friendly.find(params[:slug])
    @page = Goals::BuildPageService.new(goal: @goal).tap(&:call)
  end
end
