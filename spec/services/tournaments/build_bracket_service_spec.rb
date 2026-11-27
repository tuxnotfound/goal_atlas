require "rails_helper"

RSpec.describe Tournaments::BuildBracketService do
  let(:tournament) { create(:tournament, year: 2022) }
  let(:teams) { %w[ARG CRO FRA MAR].index_with { create(:team, name: it, fifa_code: it) } }

  def ko(stage, home, away, winner, date)
    create(:match, tournament:, stage:, group_letter: nil, date:, home_team: teams[home],
                   away_team: teams[away], winner_team: teams[winner], home_score: 1, away_score: 0)
  end

  def bracket_of
    matches = Match.where(tournament:).includes(:home_team, :away_team).ordered_by_date.group_by(&:stage)
    service = described_class.new(matches_by_stage: matches)
    expect(service.call).to be(true)
    service.bracket
  end

  it "orders the semi-finals by the side of the final each one fed" do
    second = ko(:semi_final, "FRA", "MAR", "FRA", Date.new(2022, 12, 14))
    first = ko(:semi_final, "ARG", "CRO", "ARG", Date.new(2022, 12, 13))
    final = ko(:final, "ARG", "FRA", "ARG", Date.new(2022, 12, 18))
    third = ko(:third_place_playoff, "CRO", "MAR", "CRO", Date.new(2022, 12, 17))

    expect(bracket_of).to include(final:, third_place: third, semis: [first, second], rounds: %i[semi_final final])
  end

  it "keeps only the replay when two teams met twice in a round" do
    ko(:semi_final, "ARG", "CRO", nil, Date.new(2022, 12, 12))
    replay = ko(:semi_final, "ARG", "CRO", "ARG", Date.new(2022, 12, 13))
    other = ko(:semi_final, "FRA", "MAR", "FRA", Date.new(2022, 12, 14))
    ko(:final, "ARG", "FRA", "ARG", Date.new(2022, 12, 18))

    expect(bracket_of[:semis]).to eq([replay, other])
  end

  it "has no bracket without a final" do
    ko(:semi_final, "ARG", "CRO", "ARG", Date.new(2022, 12, 13))

    expect(bracket_of).to be_nil
  end
end
