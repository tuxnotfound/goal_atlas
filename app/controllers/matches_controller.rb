class MatchesController < ApplicationController
  def index
    @list = Matches::ListService.new(params.permit(:cup, :stage, :team, :vs, :ending, :stadium, :sort, :limit).to_h).tap(&:call)
  end

  def show
    @match = Match.kept.friendly.find(params[:slug])
    @page = Matches::BuildPageService.new(match: @match).tap(&:call)
  end
end
