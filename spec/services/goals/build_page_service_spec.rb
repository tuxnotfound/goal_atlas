require "rails_helper"

RSpec.describe Goals::BuildPageService do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }
  let(:croatia) { create(:team, name: "Croatia") }
  let(:cup) { create(:tournament, year: 2022) }
  let(:messi) { create(:player, name: "Lionel Messi", nationality_team: argentina) }
  let(:final) do
    create(:match, tournament: cup, stage: :final, home_team: argentina, away_team: france, home_score: 3, away_score: 3,
                   date: Date.new(2022, 12, 18), result_type: :after_penalties, home_penalties: 4, away_penalties: 2, winner_team: argentina)
  end
  let(:semi) do
    create(:match, tournament: cup, stage: :semi_final, home_team: argentina, away_team: croatia, home_score: 3, away_score: 0,
                   date: Date.new(2022, 12, 13), winner_team: argentina)
  end

  def score(match, minute, home, away, **)
    create(:goal, match:, minute:, score_after_goal_home: home, score_after_goal_away: away, scoring_team: home > away ? match.home_team : match.away_team, **)
  end

  it "places the goal in its match, at its World Cup and among its scorer's goals" do
    earlier = score(semi, 34, 1, 0, player: messi, goal_type: :penalty)
    first = score(final, 23, 1, 0, player: messi, goal_type: :penalty)
    late = score(final, 108, 3, 2, player: messi, period: :extra_time_first)
    level = score(final, 80, 2, 2, period: :second_half, scoring_team: france)
    service = described_class.new(goal: late)

    expect(service.call).to be(true)
    expect(service.in_match).to eq([first, level, late])
    expect([service.match_place, service.previous_goal, service.next_goal]).to eq([3, level, nil])
    expect([service.cup_place, service.cup_goals]).to eq([4, 4])
    expect(service.career).to eq([earlier, first, late])
    expect(service.career_place).to eq(3)
  end

  it "opens the video whose start was checked, and keeps the other links to it" do
    goal = score(final, 23, 1, 0, player: messi)
    unchecked = create(:video_link, linkable: goal, source: :youtube_official, url: "https://www.youtube.com/watch?v=aaaaaaaaaaa")
    checked = create(:video_link, linkable: goal, source: :youtube_official, url: "https://www.youtube.com/watch?v=bbbbbbbbbbb",
                                  starts_at_seconds: 60, timestamp_validated_at: Time.current)
    create(:video_link, linkable: goal, url: "https://www.youtube.com/watch?v=ccccccccccc", is_active: false)
    service = described_class.new(goal:)

    service.call
    expect(service.video).to eq(checked)
    expect(service.more_videos).to eq([unchecked])
  end

  it "lays out lanes of goals like it: the same tag, the same round, the same two nations" do
    volley = GoalTag.create!(name: "Volley")
    goal = score(final, 81, 2, 2, scoring_team: france)
    goal.goal_tags << volley
    other_volley = score(semi, 39, 2, 0)
    other_volley.goal_tags << volley
    old_final = create(:match, tournament: create(:tournament, year: 2018), stage: :final, home_team: france, away_team: croatia,
                               home_score: 4, away_score: 2, date: Date.new(2018, 7, 15), winner_team: france)
    in_old_final = score(old_final, 18, 1, 0)
    meeting = create(:match, tournament: create(:tournament, year: 1978), home_team: argentina, away_team: france,
                             home_score: 2, away_score: 1, date: Date.new(1978, 6, 6), winner_team: argentina)
    in_meeting = score(meeting, 45, 1, 0)
    score(final, 23, 1, 0)
    service = described_class.new(goal:)

    service.call
    expect(service.lanes.map { [it.key, it.goals, it.total] })
      .to eq([["tag", [other_volley], 1], ["stage", [in_old_final], 1], ["pair", [in_meeting], 1]])
  end

  it "keeps an own goal out of its scorer's goals and sets it with the other own goals" do
    goal = score(final, 40, 1, 0, goal_type: :own_goal, player: create(:player, nationality_team: france))
    other = score(semi, 12, 1, 0, goal_type: :own_goal, player: create(:player, nationality_team: croatia))
    service = described_class.new(goal:)

    service.call
    expect(service.career).to be_empty
    expect(service.career_place).to be_nil
    expect(service.lanes.first.key).to eq("own_goal")
    expect(service.lanes.first.goals).to eq([other])
  end

  it "refuses to build without a goal" do
    expect(described_class.new(goal: nil).call).to be(false)
  end
end
