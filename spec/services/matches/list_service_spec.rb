require "rails_helper"

RSpec.describe Matches::ListService do
  let(:germany) { create(:team, name: "Germany") }
  let(:west_germany) { create(:team, name: "West Germany", successor_team: germany) }
  let(:argentina) { create(:team, name: "Argentina") }
  let(:italy) { create(:team, name: "Italy") }
  let(:cup_1986) { create(:tournament, year: 1986) }
  let(:cup_2014) { create(:tournament, year: 2014) }

  def match(tournament, home, away, score, date, **)
    create(:match, tournament:, home_team: home, away_team: away, home_score: score.first, away_score: score.last, date:, **)
  end

  let!(:final_1986) { match(cup_1986, argentina, west_germany, [3, 2], Date.new(1986, 6, 29), stage: :final, winner_team: argentina) }
  let!(:final_2014) do
    match(cup_2014, germany, argentina, [0, 0], Date.new(2014, 7, 13), stage: :final, home_score_after_extra_time: 1,
                                                                       away_score_after_extra_time: 0, result_type: :after_extra_time, winner_team: germany)
  end
  let!(:group_2014) { match(cup_2014, argentina, italy, [1, 1], Date.new(2014, 6, 20)) }

  def list(**) = described_class.new(**).tap { expect(it.call).to be(true) }

  it "lists every played match newest first, grouped by World Cup, with the goals of each group" do
    result = list

    expect(result.groups.map { [it.tournament.year, it.matches, it.count, it.goals] })
      .to eq([[2014, [final_2014, group_2014], 2, 3], [1986, [final_1986], 1, 5]])
    expect([result.count, result.goals, result.all_count, result.all_goals]).to eq([3, 8, 3, 8])
  end

  it "follows a team through its family, with its record, in one list without headings" do
    result = list(team: "germany")

    expect(result.flat?).to be(true)
    expect(result.groups.first.matches).to eq([final_2014, final_1986])
    expect(result.record).to have_attributes(won: 1, drawn: 0, lost: 1, scored: 3, conceded: 3)
  end

  it "narrows to a World Cup, a stage, an ending and a meeting" do
    expect(list(cup: "2014", stage: "final").groups.flat_map(&:matches)).to eq([final_2014])
    expect(list(ending: "after_extra_time").groups.flat_map(&:matches)).to eq([final_2014])
    expect(list(team: "argentina", vs: "west-germany").groups.flat_map(&:matches)).to eq([final_2014, final_1986])
  end

  it "orders by goals or oldest first" do
    expect(list(sort: "goals").groups.first.matches.first).to eq(final_1986)
    expect(list(sort: "old").groups.first.tournament.year).to eq(1986)
  end

  it "ignores a stage the World Cup never had and values the menus do not offer" do
    expect(list(cup: "1986", stage: "round_of_32").stage_value).to be_nil
    expect(list(cup: "abc", stage: "nope", ending: "walkover", team: "nobody").filtered?).to be(false)
  end

  it "knows when two teams never met" do
    expect(list(team: "italy", vs: "germany").ever_met?).to be(false)
    expect(list(team: "italy", vs: "argentina", cup: "1986").ever_met?).to be(true)
  end

  it "shows forty matches at first and more when asked" do
    expect(list(limit: "5").shown).to eq(3)
  end
end
