require "rails_helper"

RSpec.describe Tournaments::DescribeFatesService do
  it "says where each team went out, and where a final round ended the World Cup" do
    tournament = create(:tournament, year: 1950)
    first = play(tournament, :group_stage, "ARG", "KSA", [1, 0], [6, 24], letter: "1")
    last = play(tournament, :second_group_stage, "ARG", "FRA", [2, 1], [7, 16])
    groups = Tournaments::RankGroupsService.new(matches_by_stage: { "group_stage" => [first], "second_group_stage" => [last] })
                                           .tap(&:call).stages
    service = described_class.new(groups:, knockouts: [])

    expect(service.call).to be(true)
    expect(service.fates[team("ARG").id]).to eq("won Group 1, then won the final round")
    expect(service.fates[team("FRA").id]).to eq("second in the final round")
    expect(service.fates[team("KSA").id]).to eq("second in Group 1, out in the group stage")
  end
end
