require "rails_helper"

RSpec.describe Tournaments::PickHighlightsService do
  it "picks the final's hat-trick, the fastest goal, the biggest win and the busiest match" do
    tournament = mini_world_cup
    matches = Match.where(tournament:).includes(:home_team, :away_team).ordered_by_date.to_a
    goals = Goal.where(match: matches).includes(:player).ordered_within_match.group_by(&:match_id)
    service = described_class.new(matches:, goals_by_match: goals)

    expect(service.call).to be(true)
    expect(service.cards.map { [it.title, it.detail] }).to eq(
      [["A hat-trick in the final", "Kylian Mbappé at 80′, 81′ and 118′."],
       ["The fastest goal", "Lionel Messi in the 2nd minute."],
       ["The biggest win", "France 4–0 Denmark."],
       ["The most goals in a match", "Argentina 3–3 France, six goals."]]
    )
  end
end
