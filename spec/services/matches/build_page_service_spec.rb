require "rails_helper"

RSpec.describe Matches::BuildPageService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }
  let(:poland) { create(:team, name: "Poland") }
  let(:cup) { create(:tournament, year: 2022) }

  def play(home, away, score, date, **)
    create(:match, tournament: cup, home_team: home, away_team: away, home_score: score.first, away_score: score.last, date:, **)
  end

  it "gathers the goals, each side's road at this World Cup, the matches either side, and the meetings" do
    group = play(poland, argentina, [0, 2], Date.new(2022, 11, 30), winner_team: argentina)
    french = play(france, poland, [3, 1], Date.new(2022, 12, 4), stage: :round_of_16, winner_team: france)
    final = play(argentina, france, [3, 3], Date.new(2022, 12, 18), stage: :final, result_type: :after_penalties,
                                                                     home_penalties: 4, away_penalties: 2, winner_team: argentina)
    old = create(:match, tournament: create(:tournament, year: 1978), home_team: argentina, away_team: france, home_score: 2, away_score: 1,
                         date: Date.new(1978, 6, 6), winner_team: argentina)
    late = create(:goal, match: final, minute: 108, score_after_goal_home: 3, score_after_goal_away: 2)
    early = create(:goal, match: final, minute: 23, score_after_goal_home: 1, score_after_goal_away: 0)
    service = described_class.new(match: final)

    expect(service.call).to be(true)
    expect(service.goals).to eq([early, late])
    expect(service.roads.map { |road| [road.team.name, road.legs.map { [it.opponent.name, it.result, it.scored, it.conceded] }] })
      .to eq([["Argentina", [["Poland", "W", 2, 0]]], ["France", [["Poland", "W", 3, 1]]]])
    expect([service.previous_match, service.next_match]).to eq([french, nil])
    expect(service.meetings).to eq([old, final])
    expect(service.cup_size).to eq(3)
    expect(group).to be_persisted
  end

  it "refuses to build without a match" do
    expect(described_class.new(match: nil).call).to be(false)
  end
end
