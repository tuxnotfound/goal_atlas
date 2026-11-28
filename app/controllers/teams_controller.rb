class TeamsController < ApplicationController
  def show
    @team = Team.kept.friendly.find(params[:slug])

    # Predecessor teams (e.g. West Germany) redirect to their canonical
    # successor so /teams/west-germany funnels into /teams/germany. The
    # successor page aggregates the predecessor's history below.
    if @team.successor_team
      redirect_to team_path(@team.successor_team), status: :moved_permanently
      return
    end

    @page = Teams::BuildPageService.new(team: @team, **params.permit(:cup, :list, :list_cup, :limit).to_h.symbolize_keys).tap(&:call)
  end
end
