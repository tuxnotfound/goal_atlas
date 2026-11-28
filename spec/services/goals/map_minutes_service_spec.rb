require "rails_helper"

RSpec.describe Goals::MapMinutesService do
  let(:match) { create(:match) }

  it "gives every minute of play a bar, and each minute added a bar after its half" do
    create(:goal, match:, minute: 45, stoppage_time: 3)
    create(:goal, match:, minute: 90, stoppage_time: 1)
    create_list(:goal, 2, match:, minute: 75)
    service = described_class.new(goals: Goal.kept)

    expect(service.call).to be(true)
    expect(service.bins.map(&:key).first(48).last(4)).to eq(["45", "45+1", "45+2", "45+3"])
    expect(service.bins.size).to eq(120 + 3 + 1)
    expect(service.counts[service.bin("75").index]).to eq(2)
    expect(service.busiest.label).to eq("75′")
    expect(service.stretches["after90"].map(&:key)).to eq(["90+1", "90+1"])
  end

  it "places each bar in play order, added time before the next half" do
    service = described_class.new(goals: Goal.none).tap(&:call)

    expect(service.bin("45").place).to be < service.bin("46").place
    expect(service.busiest).to be_nil
  end
end
