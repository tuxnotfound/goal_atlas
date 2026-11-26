require "rails_helper"

RSpec.describe "Home", type: :request do
  let(:wall) do
    Wall.new("sprite" => "wall-0123456789ab.webp", "columns" => 25, "faces" => [
      { "name" => "Davor Šuker", "slug" => "davor-suker", "team" => "Croatia", "code" => "CRO",
        "goals" => 6, "years" => [1990, 1998, 2002] },
      { "name" => "Gianluigi Buffon", "slug" => "gianluigi-buffon", "team" => "Italy", "code" => "ITA",
        "goals" => 0, "years" => [1998, 2002, 2006, 2010, 2014] }
    ])
  end

  # The real manifest in storage/wall belongs to development, not to these examples.
  before { allow(Wall).to receive(:current).and_return(nil) }

  describe "GET /" do
    it "is the application root, with the offer and the way in to the World Cups" do
      create(:tournament, :wc_2022)
      create(:tournament, year: 2018, name: "FIFA World Cup 2018", host_countries: ["Russia"])

      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("<title>Every World Cup goal in history — The Goal Atlas</title>")
      expect(response.body).to include("Every World Cup goal in history.")
      expect(response.body).to include("2018 to 2022")
      expect(response.body).to include("2 World Cups")
      expect(response.body).to include('href="/world-cups"').and include("Start with a World Cup")
    end

    it "has one search box, which submits to the search page" do
      get "/"

      expect(response.body.scan('name="q"').size).to eq(1)
      expect(response.body).to include('action="/search"')
    end

    it "shows every face on the wall as a link to its player" do
      allow(Wall).to receive(:current).and_return(wall)

      get "/"

      expect(response.body).to include("url(/wall/wall-0123456789ab.webp)")
      expect(response.body).to include('href="/players/davor-suker"').and include('aria-label="Davor Šuker"')
      expect(response.body).to include('data-record="6 goals"')
      expect(response.body).to include('data-hay="davor šuker davor suker croatia cro 1990 1998 2002"')
    end

    it "counts World Cups for a player who never scored" do
      allow(Wall).to receive(:current).and_return(wall)

      get "/"

      expect(response.body).to include('href="/players/gianluigi-buffon"').and include('data-record="5 World Cups"')
    end

    it "still renders before any wall has been built" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("wall-face")
    end
  end
end
