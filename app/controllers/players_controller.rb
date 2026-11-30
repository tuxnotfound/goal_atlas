class PlayersController < ApplicationController
  def show
    @player = Player.kept.includes(:selected_portrait, :nationality_team).friendly.find(params[:slug])
    @page = Players::BuildPageService.new(player: @player, cup: params[:cup]).tap(&:call)
  end
end
