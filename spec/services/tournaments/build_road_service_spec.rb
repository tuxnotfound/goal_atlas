require "rails_helper"

RSpec.describe Tournaments::BuildRoadService do
  def road_for(tournament)
    matches = Match.where(tournament:).includes(:home_team, :away_team).ordered_by_date.to_a
    by_stage = matches.group_by(&:stage)
    bracket = Tournaments::BuildBracketService.new(matches_by_stage: by_stage).tap(&:call).bracket
    groups = Tournaments::RankGroupsService.new(matches_by_stage: by_stage).tap(&:call).stages
    knockouts = matches.select { Match::KNOCKOUT_STAGES.include?(it.stage) }
    described_class.new(groups:, bracket:, knockouts:).tap { expect(it.call).to be(true) }
  end

  it "lays every stage out in one arena, the final over the match for third place" do
    road = road_for(mini_world_cup)

    expect(road.height).to eq(580)
    expect(road.stages.map { [it.key, it.count] }).to eq([["group_stage", 6], ["semi_final", 2], ["final", 1]])
    expect(road.cards.map { it.group.letter }).to eq(%w[A B])
    expect(road.cards).to all(have_attributes(split: true))
    final, *semis = road.tiles.reject(&:third).sort_by(&:depth)
    expect(final).to have_attributes(rect: [0.0, 0.0, 1.0, 0.7], layout: "wide")
    expect(semis.map(&:rect)).to eq([[0.0, 0.0, 0.5, 1.0], [0.5, 0.0, 0.5, 1.0]])
    expect(semis.map(&:mirror)).to eq([false, true])
    expect(road.tiles.find(&:third).rect).to eq([0.25, 0.7, 0.5, 0.3])
  end

  it "says how far each team went and which stages it played" do
    road = road_for(mini_world_cup)

    expect(road.fates[team("ARG").id]).to eq("won Group A, then won the final")
    expect(road.fates[team("CRO").id]).to eq("second in Group A, then lost in the semi-finals and won the third-place match")
    expect(road.fates[team("KSA").id]).to eq("third in Group A, out in the group stage")
    expect(road.played["final"]).to contain_exactly(team("ARG").id, team("FRA").id, team("CRO").id, team("MAR").id)
  end
end
