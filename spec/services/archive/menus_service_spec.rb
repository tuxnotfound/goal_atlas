require "rails_helper"

RSpec.describe Archive::MenusService do
  let(:germany) { create(:team, name: "Germany") }
  let(:west_germany) { create(:team, name: "West Germany", successor_team: germany) }
  let(:brazil) { create(:team, name: "Brazil") }
  let(:cup_1974) { create(:tournament, year: 1974) }
  let(:cup_2026) { create(:tournament, year: 2026) }

  before do
    create(:match, tournament: cup_1974, home_team: west_germany, away_team: brazil, stage: :second_group_stage)
    create(:match, tournament: cup_2026, home_team: germany, away_team: brazil, stage: :round_of_32)
    create(:match, tournament: create(:tournament, year: 2030), result_type: :scheduled)
  end

  it "offers the World Cups played, every stage, and one team a family" do
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.cups.map(&:year)).to eq([2026, 1974])
    expect(service.stages.map(&:label)).to eq(["Finals", "Third place", "Semi-finals", "Quarter-finals", "Round of 16", "Round of 32", "Second round", "Groups"])
    expect(service.stages.none?(&:missing)).to be(true)
    expect(service.teams.map(&:name)).to include("Brazil", "Germany")
    expect(service.teams.map(&:name)).not_to include("West Germany")
  end

  it "marks the stages the World Cup picked never had" do
    service = described_class.new(tournament: cup_1974).tap(&:call)

    expect(service.stages.reject(&:missing).map(&:key)).to eq(["second_group_stage"])
  end
end
