require "rails_helper"

RSpec.describe Faces::CutService do
  let(:faces) { Pathname(Dir.mktmpdir("faces")) }
  let(:portraits) { Pathname(Dir.mktmpdir("portraits")) }

  before do
    allow(Faces).to receive_messages(root: faces, portraits_root: portraits)
    Vips::Image.black(208, 228).add([200, 150, 100]).cast(:uchar).copy(interpretation: :srgb)
               .write_to_file(portraits.join("lionel-messi_1700000000.png").to_s)
  end

  after { [faces, portraits].each { FileUtils.rm_rf(it) } }

  it "cuts a small webp face from the portrait and keeps it" do
    service = described_class.new(size: "s", filename: "lionel-messi_1700000000.webp")

    expect(service.call).to be(true)
    expect(service.path).to eq(faces.join("s", "lionel-messi_1700000000.webp"))
    image = Vips::Image.new_from_file(service.path.to_s)
    expect([image.width, image.height]).to eq([160, 176])
  end

  it "serves a face it already cut without cutting it again" do
    faces.join("l").mkpath
    faces.join("l", "lionel-messi_1700000000.webp").binwrite("kept")

    service = described_class.new(size: "l", filename: "lionel-messi_1700000000.webp")

    expect(service.call).to be(true)
    expect(service.path.read).to eq("kept")
  end

  it "refuses a size it does not cut" do
    expect(described_class.new(size: "xl", filename: "lionel-messi_1700000000.webp").call).to be(false)
  end

  it "refuses a name that is not a face's" do
    expect(described_class.new(size: "s", filename: "../secrets.webp").call).to be(false)
  end

  it "refuses a face whose portrait is missing" do
    service = described_class.new(size: "s", filename: "nobody_1700000000.webp")

    expect(service.call).to be(false)
    expect(service.errors[:filename]).to include("has no portrait")
  end
end
