require "rails_helper"

RSpec.describe Tournaments::LayOutKnockoutsService do
  it "splits the final's space for each earlier round and mirrors the right half" do
    final = build(:match)
    semis = build_list(:match, 2)
    quarters = build_list(:match, 4)
    bracket = { final:, third_place: nil, semis:, quarters:, round_of_16: [], round_of_32: [],
                rounds: %i[quarter_final semi_final final] }
    service = described_class.new(bracket:, height: 580)

    expect(service.call).to be(true)
    tiles = service.tiles.index_by(&:match)
    expect(tiles[final]).to have_attributes(rect: [0.0, 0.0, 1.0, 1.0], layout: "wide", zoom: 2.54)
    expect(quarters.map { tiles[it].rect }).to eq([[0.0, 0.0, 0.5, 0.5], [0.0, 0.5, 0.5, 0.5], [0.5, 0.0, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]])
    expect(quarters.map { tiles[it].mirror }).to eq([false, false, true, true])
  end

  it "lays out nothing without a bracket" do
    service = described_class.new(bracket: nil, height: 580)

    expect(service.call).to be(true)
    expect(service.tiles).to be_empty
  end
end
