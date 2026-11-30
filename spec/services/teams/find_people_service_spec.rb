require "rails_helper"

RSpec.describe Teams::FindPeopleService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }

  def scored(player, year, count = 1)
    match = create(:match, tournament: Tournament.find_by(year:) || create(:tournament, year:), home_team: argentina, away_team: france,
                           home_score: count, away_score: 0, date: Date.new(year, 6, 1))
    count.times { |index| create(:goal, match:, player:, scoring_team: argentina, minute: 10 + index, score_after_goal_home: index + 1) }
  end

  it "ranks the scorers, puts the leading totals on a podium and keeps every award" do
    messi = create(:player, name: "Lionel Messi", nationality_team: argentina)
    maradona = create(:player, name: "Diego Maradona", nationality_team: argentina)
    stabile = create(:player, name: "Guillermo Stábile", nationality_team: argentina)
    scored(messi, 2014, 3)
    scored(messi, 2022, 2)
    scored(maradona, 1986, 2)
    scored(stabile, 1930, 2)
    create(:tournament_award, tournament: Tournament.find_by(year: 2022), player: messi, award_type: :golden_ball)
    create(:tournament_award, tournament: Tournament.find_by(year: 1986), player: maradona, award_type: :golden_ball)
    service = described_class.new(team: argentina)

    expect(service.call).to be(true)
    expect(service.scorers.map { [it.player.name, it.goals, it.years] })
      .to eq([["Lionel Messi", 5, [2014, 2022]], ["Diego Maradona", 2, [1986]], ["Guillermo Stábile", 2, [1930]]])
    expect(service.podium.map { [it.count, it.holders.map(&:name)] }).to eq([[5, ["Lionel Messi"]], [2, ["Diego Maradona", "Guillermo Stábile"]]])
    expect(service.awards.map { [it.award, it.winners.map { |winner| [winner.player.name, winner.years] }] })
      .to eq([["Golden Ball", [["Diego Maradona", [1986]], ["Lionel Messi", [2022]]]]])
    expect(service.goals).to eq(9)
  end

  it "keeps a crowd of players level on one total off the podium" do
    5.times { |index| scored(create(:player, nationality_team: argentina), 2022 - (index * 4)) }
    service = described_class.new(team: argentina)

    service.call
    expect(service.podium).to be_empty
    expect(service.rest.size).to eq(5)
  end

  it "refuses to look without a team" do
    expect(described_class.new(team: nil).call).to be(false)
  end
end
