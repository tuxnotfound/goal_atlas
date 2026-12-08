require 'rails_helper'

RSpec.describe "Players", type: :request do
  describe "GET /players/:slug" do
    let!(:argentina) { create(:team, name: "Argentina") }
    let!(:messi)     { create(:player, :messi, nationality_team: argentina) }

    it "renders the player page" do
      get player_path(messi)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Lionel Messi")
    end

    it "shows the player's nationality team linked" do
      get player_path(messi)
      expect(response.body).to include(team_path(argentina))
      expect(response.body).to include("Argentina")
    end

    it "lists the player's goals" do
      france  = create(:team, name: "France")
      tournament = create(:tournament, :wc_2022)
      stadium = create(:stadium, :lusail)
      match = create(:match,
                     tournament: tournament, stadium: stadium,
                     home_team: argentina, away_team: france,
                     stage: :final, date: Date.new(2022, 12, 18))
      create(:goal,
             match: match, player: messi, scoring_team: argentina,
             minute: 23, period: :first_half, goal_type: :penalty,
             score_after_goal_home: 1, score_after_goal_away: 0)

      get player_path(messi)
      expect(response.body).to include("1 goal at the 2022 World Cup")
      expect(response.body).to include(goal_path(Goal.last))
      expect(response.body).to include("Final · Penalty · Made it 1–0")
    end

    it "shows a player without a World Cup goal by how far his team went" do
      create(:tournament_participation, player: messi, tournament: create(:tournament, year: 2018))

      get player_path(messi)
      expect(response.body).to include("How far Argentina went with him in the squad.")
      expect(response.body).not_to include('id="highlights"')
    end

    it "counts every World Cup the player took part in, not only scoring ones" do
      create(:tournament_participation, player: messi, tournament: create(:tournament, year: 2018))
      create(:tournament_participation, player: messi, tournament: create(:tournament, year: 2022))

      get player_path(messi)
      expect(response.body).to include("At two World Cups: 2018 and 2022.")
      expect(response.body).to include("World Cup 2018 →").and include("World Cup 2022 →")
    end

    it "404s for unknown slug" do
      get "/players/no-such-player"
      expect(response).to have_http_status(:not_found)
    end

    it "excludes discarded players" do
      messi.discard
      get player_path(messi)
      expect(response).to have_http_status(:not_found)
    end

    it "marks the page noindex when the archive shows him in no match" do
      create(:tournament_participation, player: messi, tournament: create(:tournament, year: 2018))

      get player_path(messi)
      expect(response.body).to include('<meta name="robots" content="noindex,follow">')
    end

    it "leaves the page indexable once he has a goal" do
      create(:goal, player: messi)

      get player_path(messi)
      expect(response.body).not_to include('name="robots"')
    end

    it "keeps the title free of the country when no other player has the name" do
      get player_path(messi)
      expect(response.body).to include("<title>Lionel Messi: World Cup Goals")
    end

    it "names the country in the title and description when two players share a name" do
      uruguay  = create(:player, name: "Luis Suárez", nationality_team: create(:team, name: "Uruguay"))
      colombia = create(:player, name: "Luis Suárez", nationality_team: create(:team, name: "Colombia"))

      get player_path(uruguay)
      expect(response.body).to include("<title>Luis Suárez (Uruguay): World Cup Goals")
      expect(response.body).to include('<meta name="description" content="Luis Suárez (Uruguay) at the FIFA World Cup')

      get player_path(colombia)
      expect(response.body).to include("<title>Luis Suárez (Colombia): World Cup Goals")
      expect(response.body).to include('<meta name="description" content="Luis Suárez (Colombia) at the FIFA World Cup')
    end
  end
end
