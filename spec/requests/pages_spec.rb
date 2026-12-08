require 'rails_helper'

RSpec.describe "Pages", type: :request do
  describe "GET /about" do
    it "renders the about page" do
      get about_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("About The Goal Atlas")
    end

    it "credits the Fjelstul World Cup Database the way its licence asks" do
      get about_path
      # CC BY-SA 4.0: the author's name, the copyright notice, the source and the licence.
      expect(response.body).to include("© 2023 Joshua C. Fjelstul, Ph.D.")
      expect(response.body).to include("https://www.github.com/jfjelstul/worldcup")
      expect(response.body).to include("https://creativecommons.org/licenses/by-sa/4.0/legalcode")
    end

    it "names API-Football as the source of the 2026 data" do
      get about_path
      expect(response.body).to include("datasets for 1930 to 2022")
      expect(response.body).to include(">API-Football</a>")
      expect(response.body).to include("https://www.api-football.com")
    end
  end

  describe "GET /privacy" do
    it "renders the privacy policy with the required AdSense advertising disclosures" do
      get privacy_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Privacy Policy")
      # Google requires the third-party advertising-cookie disclosure and an opt-out link.
      expect(response.body).to include("Third-party vendors, including Google, use cookies")
      expect(response.body).to include("https://www.google.com/settings/ads")
    end
  end

  describe "GET /contact" do
    it "renders the contact page with the contact email" do
      get contact_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Contact")
      expect(response.body).to include("tuxnotfound@cioga.eu")
    end
  end

  describe "the footer" do
    it "links to the project's Openstage page, followable" do
      get about_path
      link = response.body[%r{<a [^>]*href="https://openstage\.dev/tuxnotfound/goal_atlas"[^>]*>}]
      expect(link).to be_present
      expect(link).not_to include("nofollow")
    end
  end

  describe "GET /sitemap.xml" do
    it "lists the new informational pages" do
      get sitemap_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(about_url)
      expect(response.body).to include(privacy_url)
      expect(response.body).to include(contact_url)
    end

    it "lists a scorer and leaves out a player with only a squad year" do
      scorer = create(:goal).player
      squad_only = create(:player)
      create(:tournament_participation, player: squad_only)

      get sitemap_path

      expect(response.body).to include("<loc>#{player_url(scorer)}</loc>")
      expect(response.body).not_to include("<loc>#{player_url(squad_only)}</loc>")
    end

    it "leaves out a team that redirects to its successor" do
      germany = create(:team, :germany)
      west_germany = create(:team, :west_germany, successor_team: germany)

      get sitemap_path

      expect(response.body).to include("<loc>#{team_url(germany)}</loc>")
      expect(response.body).not_to include("<loc>#{team_url(west_germany)}</loc>")
    end
  end
end
