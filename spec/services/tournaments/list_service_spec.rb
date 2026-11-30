require "rails_helper"

RSpec.describe Tournaments::ListService do
  let(:germany) { create(:team, name: "Germany", fifa_code: "GER") }
  let(:west_germany) { create(:team, name: "West Germany", fifa_code: "FRG", successor_team: germany) }
  let(:brazil) { create(:team, name: "Brazil", fifa_code: "BRA") }

  def goals_for(tournament, player, count)
    match = create(:match, tournament:)
    create_list(:goal, count, match:, player:)
  end

  it "lists every World Cup with its goals, top scorers and watchable videos, newest first" do
    old = create(:tournament, year: 1990, winner_team: west_germany)
    recent = create(:tournament, year: 2014, winner_team: germany)
    goals_for(recent, create(:player, name: "James Rodríguez"), 2)
    watched = goals_for(recent, create(:player, name: "Thomas Müller"), 2).first
    create(:video_link, linkable: watched, timestamp_validated_at: Time.current)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.editions.map { it.tournament.year }).to eq([2014, 1990])
    expect(service.editions.first).to have_attributes(goals: 4, watchable: 1, top_goals: 2)
    expect(service.editions.first.top_scorers.map(&:name)).to eq(["James Rodríguez", "Thomas Müller"])
    expect(service.editions.last).to have_attributes(tournament: old, goals: 0, watchable: 0, top_scorers: [])
  end

  it "counts a title won under an earlier name for the nation today, most titles first" do
    create(:tournament, year: 1954, winner_team: west_germany)
    create(:tournament, year: 2014, winner_team: germany)
    create(:tournament, year: 2002, winner_team: brazil)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.champions.map { [it.team.name, it.titles.map(&:year)] }).to eq([["Germany", [1954, 2014]], ["Brazil", [2002]]])
  end
end
