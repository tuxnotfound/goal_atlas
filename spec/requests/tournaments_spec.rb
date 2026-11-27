require 'rails_helper'

RSpec.describe "Tournaments", type: :request do
  describe "GET /world-cups" do
    it "renders the tournaments index" do
      create(:tournament, :wc_2022)
      create(:tournament, year: 2018, name: "FIFA World Cup 2018", host_countries: ["Russia"])

      get tournaments_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("World Cups")
      expect(response.body).to include("Qatar")
      expect(response.body).to include("Russia")
    end

    it "orders tournaments by year descending" do
      create(:tournament, year: 2018, name: "FIFA World Cup 2018", host_countries: ["Russia"])
      create(:tournament, :wc_2022)

      get tournaments_path
      expect(response.body.scan(%r{href="/world-cups/(\d{4})"}).flatten).to eq(%w[2022 2018])
    end

    it "renders an empty-state message when there are no tournaments" do
      get tournaments_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No tournaments in the archive yet")
    end
  end

  describe "GET /world-cups/:year" do
    let!(:tournament) { mini_world_cup }

    it "renders the champion, the road from the groups to the final, the awards and the highlights" do
      get "/world-cups/2022"

      expect(response).to have_http_status(:ok)
      body = response.body
      expect(body).to include("FIFA World Cup 2022", "Argentina", "Drew 3–3 with France in the final and won 4–2 on penalties.")
      expect(body).to include("The road to the final", 'data-key="group_stage"', 'data-key="semi_final"', 'data-key="final"')
      expect(body).to include("Group A", "Saudi Arabia", "See the whole final →", "Third place")
      expect(body).to include("Top scorer", "Kylian Mbappé", "A hat-trick in the final")
    end

    it "uses /world-cups/2022 via path helper" do
      expect(tournament_path(tournament)).to eq("/world-cups/2022")
    end

    it "404s for an unknown year" do
      get "/world-cups/1999"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /world-cups/2026 placeholder knockout bracket" do
    let!(:tournament) { create(:tournament, year: 2026, name: "FIFA World Cup 2026", host_countries: ["United States"]) }

    before do
      # Full 32-match knockout skeleton (as seeded in production), all teams TBD…
      YAML.load_file(Rails.root.join("db/data/wc2026/knockout.yml"), permitted_classes: [Date]).each do |e|
        create(:match, tournament: tournament, stage: e["stage"], result_type: :scheduled,
                       match_number: e["match_number"], date: e["date"],
                       home_team: nil, away_team: nil,
                       home_source_label: e["home"], away_source_label: e["away"])
      end
      # …then fill one R32 slot, as the populator would.
      ger = create(:team, name: "Germany", fifa_code: "GER")
      mar = create(:team, name: "Morocco", fifa_code: "MAR")
      Match.find_by(tournament: tournament, match_number: 74).update!(home_team: ger, away_team: mar)
    end

    it "renders the full R32→Final bracket with filled and TBD slots" do
      get "/world-cups/2026"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Round of 32")     # stage button
      expect(response.body).to include("Germany")         # filled R32 team
      expect(response.body).to include("Winner Match 74")  # TBD R16 slot label
      expect(response.body).to include("3rd: C/D/F/G/H")   # still-TBD R32 third-place slot label (match 77)
    end
  end
end
