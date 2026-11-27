require "rails_helper"

RSpec.describe Tournaments::RankAwardsService do
  let(:tournament) { create(:tournament) }
  let(:messi) { create(:player, name: "Lionel Messi") }
  let(:mbappe) { create(:player, name: "Kylian Mbappé") }
  let(:alvarez) { create(:player, name: "Julián Álvarez") }
  let(:giroud) { create(:player, name: "Olivier Giroud") }

  it "ranks the top scorers by goals, players level on goals sharing a step" do
    create(:tournament_award, tournament:, player: mbappe, award_type: :golden_boot)
    create(:tournament_award, tournament:, player: alvarez, award_type: :bronze_boot)
    service = described_class.new(tournament:, goals: { mbappe => 8, messi => 7, alvarez => 4, giroud => 4 })

    expect(service.call).to be(true)
    expect(service.boot.steps.map { [it.players.map(&:name), it.number, it.caption, it.tags.values] }).to eq(
      [[["Kylian Mbappé"], 8, "goals", ["Golden Boot"]], [["Lionel Messi"], 7, "goals", []],
       [["Julián Álvarez", "Olivier Giroud"], 4, "goals each", ["Bronze Boot"]]]
    )
    expect(service.boot.subtitle).to eq("Golden and Bronze Boot")
    expect(service.boot.foot).to eq("Julián Álvarez and Olivier Giroud scored four each, so they share third.")
    expect(service.dek).to eq("Kylian Mbappé was the top scorer with eight goals, one more than Messi.")
  end

  it "puts the Ball winners on their own podium and the Golden Glove on a card" do
    create(:tournament_award, tournament:, player: messi, award_type: :golden_ball)
    create(:tournament_award, tournament:, player: mbappe, award_type: :silver_ball)
    keeper = create(:tournament_award, tournament:, award_type: :golden_glove)
    service = described_class.new(tournament:, goals: {})

    expect(service.call).to be(true)
    expect(service.ball.steps.map { [it.place, it.number, it.caption, it.players.first] }).to eq([[1, nil, "Golden Ball", messi], [2, nil, "Silver Ball", mbappe]])
    expect(service.singles.map { [it.award, it.player] }).to eq([["Golden Glove", keeper.player]])
    expect(service.boot).to be_nil
  end
end
