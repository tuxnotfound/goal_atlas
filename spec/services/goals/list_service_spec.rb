require "rails_helper"

RSpec.describe Goals::ListService do
  let(:spain) { create(:team, name: "Spain") }
  let(:argentina) { create(:team, name: "Argentina") }
  let(:cup) { create(:tournament, year: 2026) }
  let(:final) do
    create(:match, tournament: cup, stage: :final, home_team: spain, away_team: argentina, home_score: 0, away_score: 0,
                   home_score_after_extra_time: 2, away_score_after_extra_time: 1, result_type: :after_extra_time, winner_team: spain, date: Date.new(2026, 7, 19))
  end
  let(:group) { create(:match, tournament: cup, home_team: argentina, away_team: spain, home_score: 1, away_score: 0, winner_team: argentina, date: Date.new(2026, 6, 15)) }

  def goal(match, minute, team, home, away, **)
    create(:goal, match:, minute:, scoring_team: team, score_after_goal_home: home, score_after_goal_away: away, **)
  end

  let!(:opener) { goal(final, 45, spain, 1, 0, stoppage_time: 2, player: create(:player, name: "Mikel Oyarzabal")) }
  let!(:leveller) { goal(final, 80, argentina, 1, 1, goal_type: :penalty, period: :second_half) }
  let!(:winner) { goal(final, 106, spain, 2, 1, period: :extra_time_first, player: create(:player, name: "Ferran Torres")) }
  let!(:old_winner) { goal(group, 30, argentina, 1, 0) }

  def list(**) = described_class.new(**).tap { expect(it.call).to be(true) }

  it "lists every goal, the newest match first and its goals in the order they came" do
    expect(list.goals).to eq([opener, leveller, winner, old_winner])
    expect(list.count).to eq(4)
  end

  it "narrows to winners, penalties, a team, a stage and a scorer's name without accents" do
    expect(list(kind: "win").goals).to eq([winner, old_winner])
    expect(list(kind: "pen").goals).to eq([leveller])
    expect(list(team: "spain").goals).to eq([opener, winner])
    expect(list(stage: "final", cup: "2026").goals).to eq([opener, leveller, winner])
    expect(list(q: "oyarzabal").goals).to eq([opener])
  end

  it "narrows to the minutes picked on the map, or to a stretch the menu names" do
    expect(list(from: "41", to: "45+2").goals).to eq([opener])
    expect(list(minutes: "extra").goals).to eq([winner])
    expect(list(from: "41", to: "45+2").minutes_choice).to eq("break")
    expect(list(from: "80", to: "80").minutes_choice).to eq("custom")
  end

  it "counts the map before the pick of minutes, so it shows what another pick would give" do
    picked = list(from: "80", to: "80")

    expect(picked.count).to eq(1)
    expect(picked.map.counts.sum).to eq(4)
  end

  it "orders by the minute of play" do
    expect(list(sort: "early").goals.first).to eq(old_winner)
    expect(list(sort: "late").goals.first).to eq(winner)
    expect(list(sort: "old").goals.first).to eq(old_winner)
  end

  it "still answers the older links" do
    expect(list(tournament: "2026", type: "penalty").goals).to eq([leveller])
  end
end
