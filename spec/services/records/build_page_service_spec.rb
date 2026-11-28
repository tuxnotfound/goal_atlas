require "rails_helper"

RSpec.describe Records::BuildPageService do
  let(:brazil) { create(:team, name: "Brazil") }
  let(:peru) { create(:team, name: "Peru") }
  let(:tournament) { create(:tournament, year: 1970, winner_team: brazil) }
  let(:match) { create(:match, tournament:, home_team: brazil, away_team: peru) }

  def scorer(name, goals)
    create(:player, name:, nationality_team: brazil).tap { create_list(:goal, goals, match:, player: it, scoring_team: brazil) }
  end

  it "puts the top three numbers on the podium, level players on one step, and the rest below" do
    jairzinho = scorer("Jairzinho", 3)
    pele = scorer("Pelé", 2)
    tostao = scorer("Tostão", 2)
    rivelino = scorer("Rivelino", 1)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.scorers.steps.map { [it.count, it.holders] }).to eq([[3, [jairzinho]], [2, [pele, tostao]], [1, [rivelino]]])
    expect(service.scorers.rest).to eq([])
    expect(service.top_goals).to eq(3)
    expect(service.top_titles).to eq(1)
  end

  it "names the matches behind each hat-trick" do
    jairzinho = scorer("Jairzinho", 3)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.hat_tricks.fetch(jairzinho.id).map { [it.goals, it.opponent, it.year] }).to eq([[3, "Peru", 1970]])
  end

  it "counts a number shared by a crowd instead of listing everyone on it" do
    15.times { |n| scorer("Scorer #{n}", 1) }
    hat_tricks, = described_class.new.tap(&:call).shared

    expect(hat_tricks.board.key).to eq(:hat_tricks)
    expect(hat_tricks.tiers).to eq([])
    expect(hat_tricks.crowd).to be_nil
    participations = described_class.new.tap(&:call).shared.find { it.board.key == :participations }
    expect(participations.crowd.holders.size).to eq(15)
  end
end
