require "rails_helper"

RSpec.describe Players::BuildPageService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }
  let(:messi) { create(:player, name: "Lionel Messi", nationality_team: argentina, birth_date: Date.new(1987, 6, 24)) }

  def final_of(year, winner)
    tournament = create(:tournament, year:, winner_team: winner, start_date: Date.new(year, 6, 1))
    create(:match, tournament:, stage: :final, home_team: argentina, away_team: france, home_score: 3, away_score: 2,
                   winner_team: winner, date: Date.new(year, 7, 1))
  end

  it "gathers his World Cups, picks the last title, and ranks his goals" do
    lost = final_of(2014, france)
    won = final_of(2022, argentina)
    create(:goal, match: lost, player: messi, minute: 30)
    first = create(:goal, match: won, player: messi, minute: 23, goal_type: :penalty)
    second = create(:goal, match: won, player: messi, minute: 108, period: :extra_time_first, score_after_goal_home: 3, score_after_goal_away: 2)
    create(:goal, match: won, player: create(:player, name: "Kylian Mbappé", nationality_team: france), scoring_team: france, minute: 80,
                  score_after_goal_home: 2, score_after_goal_away: 1)
    service = described_class.new(player: messi)

    expect(service.call).to be(true)
    expect(service.cups.map { [it.year, it.goals.size, it.champion?] }).to eq([[2014, 1, false], [2022, 2, true]])
    expect(service.picked.year).to eq(2022)
    expect(service.board.all_time).to be(true)
    expect(service.board.rank).to eq(1)
    expect(service.board.steps.first.holders).to eq([messi])
    expect(service.highlights.map(&:kind)).to eq(%w[first final final best]) # the latest is in the 2022 final already
    expect(service.highlights.second.goals).to eq([service.goals.first])
    expect(service.highlights.third.goals).to eq([first, second])
  end

  it "picks the World Cup asked for" do
    final_of(2014, france)
    final_of(2022, argentina)
    create(:tournament_participation, player: messi, tournament: Tournament.find_by(year: 2014))
    create(:tournament_participation, player: messi, tournament: Tournament.find_by(year: 2022))
    service = described_class.new(player: messi, cup: "2014")

    service.call
    expect(service.picked.year).to eq(2014)
    expect(service.board).to be_nil
    expect(service.highlights).to be_empty
  end

  it "refuses to build without a player" do
    expect(described_class.new(player: nil).call).to be(false)
  end
end
