require "rails_helper"

RSpec.describe Walls::BuildService do
  let(:root) { Pathname(Dir.mktmpdir("wall")) }
  let(:files) { [] }
  let(:paper) { [254, 251, 245] }
  let(:skin) { [200, 150, 100] }

  before { stub_const("Walls::ROOT", root) }

  after do
    FileUtils.rm_rf(root)
    files.each { it.delete if it.exist? }
  end

  def paint(colour, width: 208, height: 228)
    Vips::Image.black(width, height).add(colour).cast(:uchar).copy(interpretation: :srgb)
  end

  # A selected portrait for the player, with its picture on disk unless image is nil.
  def portrait_for(player, image: paint(skin), selected: true)
    portrait = create(:stylized_portrait, player:, is_selected: selected, file_path: "spec-#{SecureRandom.hex(6)}.png")
    return portrait unless image

    portrait.absolute_path.dirname.mkpath
    image.write_to_file(portrait.absolute_path.to_s)
    files << portrait.absolute_path
    portrait
  end

  def scorer(name, goals: 0)
    create(:player, name:).tap do |player|
      portrait_for(player)
      create_list(:goal, goals, player:)
    end
  end

  # The sprite is lossy, so a colour comes back near what went in, not equal to it.
  def sprite_starts_with?(wall, colour)
    pixel = Vips::Image.new_from_file(root.join(wall.sprite).to_s).getpoint(4, 4)
    pixel.zip(colour).all? { |got, want| (got - want).abs <= 12 }
  end

  it "writes a sprite and a manifest the landing page can read" do
    pele = create(:player, name: "Pelé", nationality_team: create(:team, name: "Brazil", fifa_code: "BRA"))
    portrait_for(pele)
    [1974, 1970].each { create(:tournament_participation, player: pele, tournament: create(:tournament, year: it)) }
    create_list(:goal, 2, player: pele)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service.wall.sprite).to match(/\Awall-[a-f0-9]{12}\.webp\z/)
    expect(root.join(service.wall.sprite)).to exist
    expect(service.wall.faces).to contain_exactly(
      have_attributes(name: "Pelé", slug: "pele", team: "Brazil", code: "BRA", goals: 2, years: [1970, 1974])
    )
    expect(Wall.current.faces.map(&:name)).to eq(["Pelé"])
  end

  it "cuts every portrait to one tile and stacks the tiles in rows" do
    stub_const("#{described_class}::COLUMNS", 1)
    scorer("Pelé")
    scorer("Garrincha")
    service = described_class.new

    service.call

    sprite = Vips::Image.new_from_file(root.join(service.wall.sprite).to_s)
    expect([sprite.width, sprite.height]).to eq([described_class::TILE.first, 2 * described_class::TILE.last])
    expect([service.wall.columns, service.wall.rows]).to eq([1, 2])
  end

  it "puts the leading scorers first and leaves out whoever does not fit" do
    stub_const("#{described_class}::FRONT", 1)
    stub_const("#{described_class}::FACES", 2)
    scorer("Zagallo", goals: 1)
    scorer("Vavá", goals: 3)
    scorer("Didi")
    service = described_class.new

    service.call

    expect(service.wall.faces.map(&:name)).to eq(%w[Vavá Zagallo])
  end

  it "leaves out a player with no selected portrait on disk, and a discarded player" do
    scorer("Pelé")
    portrait_for(create(:player, name: "Unselected"), selected: false)
    portrait_for(create(:player, name: "Lost file"), image: nil)
    portrait_for(create(:player, name: "Discarded", discarded_at: Time.current))
    service = described_class.new

    service.call

    expect(service.wall.faces.map(&:name)).to eq(["Pelé"])
  end

  it "cuts inside the frame some portraits still carry" do
    framed = paint(paper, width: 400, height: 440)
             .insert(paint([30, 30, 30], width: 320, height: 400), 40, 40)
             .insert(paint(skin, width: 312, height: 396), 44, 44)
    portrait_for(create(:player), image: framed)
    service = described_class.new

    service.call

    expect(sprite_starts_with?(service.wall, skin)).to be(true)
  end

  it "leaves a portrait without a frame as it is, paper margin included" do
    loose = paint(paper, width: 400, height: 440).insert(paint(skin, width: 200, height: 300), 100, 140)
    portrait_for(create(:player), image: loose)
    service = described_class.new

    service.call

    expect(sprite_starts_with?(service.wall, paper)).to be(true)
  end

  it "builds the same sprite again for the same roster" do
    scorer("Pelé")
    first = described_class.new.tap(&:call).wall.sprite

    second = described_class.new.tap(&:call).wall.sprite

    expect(second).to eq(first)
    expect(root.glob("wall-*.webp").size).to eq(1)
  end

  it "keeps the sprite it replaces and deletes the ones before that" do
    scorer("Pelé")
    oldest = root.join("wall-aaaaaaaaaaaa.webp").tap { it.write("old") }
    replaced = root.join("wall-bbbbbbbbbbbb.webp").tap { it.write("old") }
    FileUtils.touch(oldest, mtime: 2.days.ago.to_time)
    FileUtils.touch(replaced, mtime: 1.day.ago.to_time)

    described_class.new.call

    expect(oldest).not_to exist
    expect(replaced).to exist
  end

  it "refuses to build when no selected portrait is on disk" do
    portrait_for(create(:player), image: nil)
    service = described_class.new

    expect(service.call).to be(false)
    expect(service.errors[:base]).to include("No selected portrait is on disk, so there is no wall to build")
    expect(root.join("manifest.json")).not_to exist
  end
end
