require "rails_helper"

RSpec.describe Walls::BuildEditionsService do
  let(:root) { Pathname(Dir.mktmpdir("wall")) }
  let(:files) { [] }
  let(:tournament) { create(:tournament, year: 2022) }
  let(:match) { create(:match, tournament:) }

  before { stub_const("Walls::ROOT", root) }

  after do
    FileUtils.rm_rf(root)
    files.each { it.delete if it.exist? }
  end

  def scorer(name, goals:, portrait: true)
    create(:player, name:).tap do |player|
      draw_portrait(player) if portrait
      create_list(:goal, goals, player:, match:, scoring_team: match.home_team)
    end
  end

  def draw_portrait(player)
    portrait = create(:stylized_portrait, player:, is_selected: true, file_path: "spec-#{SecureRandom.hex(6)}.png")
    portrait.absolute_path.dirname.mkpath
    Vips::Image.black(208, 228).add([200, 150, 100]).cast(:uchar).copy(interpretation: :srgb)
               .write_to_file(portrait.absolute_path.to_s)
    files << portrait.absolute_path
  end

  it "writes each World Cup's scorers and stars, the most goals first" do
    scorer("Messi", goals: 2)
    scorer("Mbappe", goals: 3)
    scorer("Nobody", goals: 1, portrait: false)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.built).to eq([2022])
    wall = EditionWall.for(2022)
    expect(wall.scorers.tiles).to eq("mbappe" => 0, "messi" => 1)
    expect(wall.stars.tile("messi")).to eq(1)
    expect(Walls.editions_root.join(wall.scorers.sprite)).to exist
  end

  it "builds nothing the second time when no scorer or portrait changed" do
    scorer("Messi", goals: 1)
    described_class.new.call!
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.built).to be_empty
  end
end
