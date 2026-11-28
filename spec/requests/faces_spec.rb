require "rails_helper"

RSpec.describe "Faces", type: :request do
  let(:faces) { Pathname(Dir.mktmpdir("faces")) }
  let(:portraits) { Pathname(Dir.mktmpdir("portraits")) }

  before do
    allow(Faces).to receive_messages(root: faces, portraits_root: portraits)
    Vips::Image.black(208, 228).add([200, 150, 100]).cast(:uchar).copy(interpretation: :srgb)
               .write_to_file(portraits.join("pele_1700000000.png").to_s)
  end

  after { [faces, portraits].each { FileUtils.rm_rf(it) } }

  it "serves a face as WebP, cacheable for a year" do
    get "/faces/s/pele_1700000000.webp"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/webp")
    expect(response.headers["Cache-Control"]).to include("public").and include("max-age=#{1.year.to_i}")
  end

  it "answers not found for a face without a portrait" do
    get "/faces/s/nobody_1700000000.webp"

    expect(response).to have_http_status(:not_found)
  end
end
