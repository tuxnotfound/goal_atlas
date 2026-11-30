require "rails_helper"

RSpec.describe Archive::SearchFactsService do
  let(:germany) { create(:team, name: "Germany") }
  let(:west_germany) { create(:team, name: "West Germany", successor_team: germany) }

  it "counts a nation's World Cups, titles, matches and goals with the teams it played as before" do
    cup = create(:tournament, year: 1990, winner_team: west_germany)
    create(:match, tournament: cup, home_team: west_germany, home_score: 1, away_score: 0)
    service = described_class.new(teams: [germany], players: [], cups: [cup], grounds: [], top: nil)

    expect(service.call).to be(true)
    expect(service.nations.fetch(germany.id)).to have_attributes(world_cups: 1, titles: 1, matches: 1, goals: 1)
    expect(service.cup_facts.fetch(cup.id)).to eq([1, 1])
  end

  it "brings a top player's goals, newest first" do
    player = create(:player)
    old = create(:goal, player:, match: create(:match, date: Date.new(2014, 6, 1)))
    recent = create(:goal, player:, match: create(:match, date: Date.new(2022, 6, 1)))
    top = Archive::SearchService::Top.new(kind: "players", record: player)
    service = described_class.new(teams: [], players: [player], cups: [], grounds: [], top:).tap(&:call)

    expect(service.top_goals).to eq([recent, old])
    expect(service.player_goals[player.id]).to eq(2)
  end
end
