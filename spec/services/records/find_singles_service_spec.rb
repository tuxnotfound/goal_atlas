require "rails_helper"

RSpec.describe Records::FindSinglesService do
  let(:hungary) { create(:team, name: "Hungary") }
  let(:korea) { create(:team, name: "South Korea") }
  let(:salvador) { create(:team, name: "El Salvador") }
  let(:old_cup) { create(:tournament, year: 1954, host_countries: ["Switzerland"]) }
  let(:new_cup) { create(:tournament, year: 1982, host_countries: ["Spain"]) }

  def single(service, kicker) = service.singles.find { it.kicker == kicker }

  it "finds the records one match, player or World Cup holds" do
    rout = create(:match, tournament: old_cup, home_team: hungary, away_team: korea, home_score: 9, away_score: 0, date: Date.new(1954, 6, 17))
    wider = create(:match, tournament: new_cup, home_team: hungary, away_team: salvador, home_score: 10, away_score: 1, date: Date.new(1982, 6, 15))
    kid = create(:player, name: "Young Gun", birth_date: Date.new(1965, 2, 1), nationality_team: hungary)
    create_list(:goal, 4, match: rout, player: create(:player, name: "Sándor Kocsis", nationality_team: hungary), scoring_team: hungary)
    create(:goal, match: wider, player: kid, scoring_team: hungary, minute: 1)
    service = described_class.new

    expect(service.call).to be(true)
    expect(single(service, "Biggest win")).to have_attributes(number: 9, name: "Hungary 10–1 El Salvador (1982)",
                                                              detail: "Also Hungary 9–0 South Korea (1954)", target: wider)
    expect(single(service, "Most goals in a match")).to have_attributes(number: 11, target: wider)
    expect(single(service, "Most goals by a player in a match")).to have_attributes(number: 4, name: "Sándor Kocsis")
    expect(single(service, "Youngest scorer")).to have_attributes(number: 17, unit: "years, 134 days", name: "Young Gun")
    expect(single(service, "Scored in the first minute")).to have_attributes(number: 1, unit: "goal", name: "The latest: Young Gun")
    expect(single(service, "Highest-scoring World Cup")).to have_attributes(number: "11.00", name: "Spain 1982")
  end

  it "finds nothing in an empty archive" do
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.singles).to eq([])
  end
end
