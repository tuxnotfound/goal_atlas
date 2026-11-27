require "rails_helper"

RSpec.describe Tournaments::BuildPageService do
  it "builds the banner, the road, the awards and the highlights of a World Cup" do
    tournament = mini_world_cup
    service = described_class.new(tournament:)

    expect(service.call).to be(true)
    expect(service.hero).to have_attributes(teams: 6, matches: 10, goals: 4, scorers: 2,
                                            dek: "Drew 3–3 with France in the final and won 4–2 on penalties. Their first title.")
    expect(service.road.stages.map(&:label)).to eq(["Groups", "Semi-finals", "Final"])
    expect(service.awards.boot.steps.first).to have_attributes(number: 3, caption: "goals")
    expect(service.highlights.map(&:title)).to include("A hat-trick in the final", "The fastest goal", "The biggest win")
  end

  it "refuses without a World Cup" do
    service = described_class.new(tournament: nil)

    expect(service.call).to be(false)
    expect(service.errors[:tournament]).to be_present
  end
end
