require "rails_helper"

RSpec.describe Wall do
  let(:root) { Pathname(Dir.mktmpdir("wall")) }
  let(:manifest) { root.join("manifest.json") }

  before { stub_const("Walls::ROOT", root) }
  after { FileUtils.rm_rf(root) }

  def write_manifest(names)
    faces = names.map { { name: it, slug: it.parameterize, team: "Brazil", code: "BRA", goals: 1, years: [1970] } }
    manifest.write(JSON.generate(sprite: "wall-0123456789ab.webp", columns: 2, built_at: Time.current.iso8601, faces:))
  end

  it "is nil until a wall has been built" do
    expect(described_class.current).to be_nil
  end

  it "reads the faces in the order the sprite holds them" do
    write_manifest(%w[Pelé Tostão Rivelino])

    wall = described_class.current

    expect(wall.sprite).to eq("wall-0123456789ab.webp")
    expect(wall.faces.map(&:name)).to eq(%w[Pelé Tostão Rivelino])
    expect(wall.faces.first).to have_attributes(slug: "pele", team: "Brazil", code: "BRA", goals: 1, years: [1970])
    expect(wall.rows).to eq(2)
  end

  it "reads the manifest again once a build has replaced it" do
    write_manifest(%w[Pelé])
    described_class.current
    write_manifest(%w[Pelé Jairzinho])
    FileUtils.touch(manifest, mtime: 1.minute.from_now.to_time)

    expect(described_class.current.faces.map(&:name)).to eq(%w[Pelé Jairzinho])
  end
end
