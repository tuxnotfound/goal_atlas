require "rails_helper"

RSpec.describe Teams::BuildPageService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }
  let(:mexico) { create(:team, name: "Mexico") }

  def play(home, away, year, stage, winner)
    create(:match, tournament: Tournament.find_by(year:) || create(:tournament, year:), home_team: home, away_team: away, stage:,
                   winner_team: winner, home_score: winner == home ? 1 : 0, away_score: winner == away ? 1 : 0, date: Date.new(year, 6, 20))
  end

  it "sets each World Cup on its rung, picks the last title, and lists the goals" do
    play(argentina, mexico, 2018, :round_of_16, mexico)
    final = play(argentina, france, 2022, :final, argentina)
    final.tournament.update!(winner_team: argentina, runner_up_team: france)
    play(argentina, mexico, 2026, :group_stage, mexico)
    service = described_class.new(team: argentina)

    expect(service.call).to be(true)
    expect(service.cups.map { [it.record.tournament.year, it.rung] }).to eq([[2018, "last16"], [2022, "champions"], [2026, "group"]])
    expect(service.rungs).not_to include("last32")
    expect(service.picked.record.tournament.year).to eq(2022)
    expect(service.picked_matches).to eq([final])
    expect(service.listing).to be_a(Goals::ListService)
    expect([service.all_matches.size, service.wins]).to eq([3, 1])
  end

  it "picks the World Cup asked for and lists the matches when asked" do
    play(argentina, mexico, 2018, :round_of_32, mexico)
    play(argentina, france, 2022, :group_stage, france)
    service = described_class.new(team: argentina, cup: "2018", list: "matches")

    service.call
    expect(service.picked.record.tournament.year).to eq(2018)
    expect(service.rungs).to include("last32")
    expect(service.listing).to be_a(Matches::ListService)
  end

  it "refuses to build without a team" do
    expect(described_class.new(team: nil).call).to be(false)
  end
end
