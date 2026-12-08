class SitemapsController < ApplicationController
  def show
    @tournaments = Tournament.kept.order(year: :asc)
    @matches     = Match.kept.order(:date, :match_number)
    @goals       = Goal.kept.order(:id)
    @players     = Player.kept.with_recorded_play.order(:name)
    # A team with a successor (West Germany) redirects to it, so only the successor is listed.
    @teams       = Team.kept.where(successor_team_id: nil).order(:name)

    expires_in 1.hour, public: true
    render layout: false
  end
end
