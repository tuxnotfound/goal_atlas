require "rails_helper"

RSpec.describe Teams::FindRivalsService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:germany) { create(:team, name: "Germany") }
  let(:west) { create(:team, name: "West Germany", successor_team: germany) }
  let(:nigeria) { create(:team, name: "Nigeria") }

  def met(home, away, winner, year)
    create(:match, tournament: create(:tournament, year:), home_team: home, away_team: away, winner_team: winner,
                   home_score: winner == home ? 1 : 0, away_score: winner == away ? 1 : 0, date: Date.new(year, 6, 1))
  end

  it "counts a nation's earlier names with it and leaves out an opponent met once" do
    met(argentina, west, west, 1958)
    met(argentina, west, argentina, 1986)
    met(germany, argentina, germany, 2014)
    met(argentina, nigeria, argentina, 1994)
    service = described_class.new(team: argentina)

    expect(service.call).to be(true)
    expect(service.rivals.map { [it.team.name, it.matches.size, it.won, it.drawn, it.lost, it.names] })
      .to eq([["Germany", 3, 1, 0, 2, ["West Germany"]]])
  end

  it "refuses to look without a team" do
    expect(described_class.new(team: nil).call).to be(false)
  end
end
