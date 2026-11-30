class TournamentsController < ApplicationController
  def index
    @list = Tournaments::ListService.new.tap(&:call)
    @wall = Wall.current
  end

  def show
    @tournament = Tournament.kept.find_by!(year: params[:year])
    @page = Tournaments::BuildPageService.new(tournament: @tournament)
    head :not_found unless @page.call
  end
end
