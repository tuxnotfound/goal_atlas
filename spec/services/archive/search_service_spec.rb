require "rails_helper"

RSpec.describe Archive::SearchService do
  let(:argentina) { create(:team, name: "Argentina", fifa_code: "ARG") }
  let(:germany) { create(:team, name: "Germany", fifa_code: "GER") }
  let(:west_germany) { create(:team, name: "West Germany", fifa_code: "FRG", successor_team: germany) }

  def search(q, only: nil) = described_class.new(q:, only:).tap { expect(it.call).to be(true) }

  it "finds a player by part of his name, accents aside, the best fit first" do
    messi = create(:player, name: "Lionel Messi")
    thomas = create(:player, name: "Thomas Müller")
    create(:player, name: "Alan Mullery")

    expect(search("mess").players).to eq([messi])
    expect(search("muller").players.first).to eq(thomas)
    expect(search("mess").top).to have_attributes(kind: "players", record: messi)
  end

  it "still finds a name with a slip of the keys" do
    argentina

    expect(search("Argntina").teams).to eq([argentina])
  end

  it "lists the meetings of two nations first, with the teams they played as before" do
    final = create(:match, home_team: west_germany, away_team: argentina, date: Date.new(1990, 7, 8))
    other = create(:match, home_team: argentina, date: Date.new(2022, 12, 18))

    result = search("argentina germany")
    expect(result.matches).to eq([final, other])
    expect(result.meetings).to eq(1)
    expect(result.counts["matches"]).to eq(2)
  end

  it "finds a World Cup by its year or its hosts, and a stadium by its city" do
    cup = create(:tournament, year: 1998, host_countries: ["France"])
    ground = create(:stadium, name: "Stade de France", city: "Saint-Denis")

    expect(search("1998").cups).to eq([cup])
    expect(search("saint-denis").grounds).to eq([ground])
    expect(search("1998").top).to have_attributes(kind: "cups", record: cup)
  end

  it "answers nothing until two letters are typed, and shows one kind when asked" do
    create(:player, name: "Ali Daei")

    expect(search("a")).to have_attributes(ready?: false, found?: false)
    expect(search("daei", only: "players")).to have_attributes(kind: "players", top: nil)
  end
end
