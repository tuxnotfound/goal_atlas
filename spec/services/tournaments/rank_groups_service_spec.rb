require "rails_helper"

RSpec.describe Tournaments::RankGroupsService do
  it "ranks each group and marks the teams that played on" do
    tournament = mini_world_cup
    matches = Match.where(tournament:).includes(:home_team, :away_team).group_by(&:stage)
    service = described_class.new(matches_by_stage: matches)

    expect(service.call).to be(true)
    group_a = service.stages.fetch("group_stage").first
    expect(group_a.letter).to eq("A")
    expect(group_a.rows.map { [it[:team].name, it[:pts], it[:advanced]] }).to eq(
      [["Argentina", 6, true], ["Croatia", 3, true], ["Saudi Arabia", 0, false]]
    )
    expect(group_a.matches.size).to eq(3)
  end
end
