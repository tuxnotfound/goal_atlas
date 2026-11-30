require "rails_helper"

RSpec.describe "Wall sprites", type: :request do
  let(:root) { Pathname(Dir.mktmpdir("wall")) }

  before do
    stub_const("Walls::ROOT", root)
    root.join("wall-0123456789ab.webp").binwrite("RIFF\x04\x00\x00\x00WEBP")
  end

  after { FileUtils.rm_rf(root) }

  it "serves the sprite as WebP, cacheable for a year" do
    get "/wall/wall-0123456789ab.webp"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/webp")
    expect(response.headers["Cache-Control"]).to include("public").and include("max-age=#{1.year.to_i}")
  end

  it "serves a World Cup page's sprite from the editions folder" do
    root.join("editions").mkpath
    root.join("editions", "edition-2022-0123456789ab.webp").binwrite("RIFF\x04\x00\x00\x00WEBP")

    get "/wall/edition-2022-0123456789ab.webp"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/webp")
  end

  it "404s when no sprite has that name" do
    get "/wall/wall-ffffffffffff.webp"

    expect(response).to have_http_status(:not_found)
  end

  it "404s for the manifest, which sits in the same folder" do
    root.join("manifest.json").write("{}")

    get "/wall/manifest.json"

    expect(response).to have_http_status(:not_found)
  end

  it "404s for a name that points outside the folder" do
    outside = root.dirname.join("wall-aaaaaaaaaaaa.webp")
    outside.write("not the wall's")

    get "/wall/..%2Fwall-aaaaaaaaaaaa.webp"

    expect(response).to have_http_status(:not_found)
  ensure
    outside.delete
  end
end
