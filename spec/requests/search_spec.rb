require "rails_helper"

RSpec.describe "Search", type: :request do
  it "shows the best answer at the top and the rest by kind" do
    create(:player, name: "Lionel Messi")
    create(:team, name: "Argentina")

    get search_path(q: "mess")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Top result · Player").and include("Lionel Messi")
    expect(response.body).to include("1 result for “mess”")
  end

  it "asks for something to look for when nothing is typed" do
    get search_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("What are you looking for?")
  end

  it "says when nothing answers" do
    get search_path(q: "zzzz")

    expect(response.body).to include("Nothing for “zzzz”.")
  end
end
