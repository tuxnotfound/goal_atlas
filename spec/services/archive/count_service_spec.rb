require "rails_helper"

RSpec.describe Archive::CountService do
  it "counts World Cups, played matches, goals, scorers and goals with a watchable video" do
    tournament = create(:tournament)
    played = create(:match, tournament:)
    create(:match, tournament:, result_type: :scheduled)
    scorer = create(:player)
    create_list(:goal, 2, match: played, player: scorer)
    own = create(:goal, match: played, goal_type: :own_goal, scoring_team: played.away_team,
                        player: create(:player, nationality_team: played.home_team))
    create(:video_link, linkable: own, timestamp_validated_at: Time.current)
    service = described_class.new

    expect(service.call).to be(true)
    expect(service).to have_attributes(world_cups: 1, matches: 1, goals: 3, scorers: 1, watchable: 1, watchable_percent: 33)
  end
end
