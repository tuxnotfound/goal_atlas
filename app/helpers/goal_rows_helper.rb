# The goal row the lists share: the minute, who scored, what the goal did to the score, the
# match, and the video.
module GoalRowsHelper
  # "penalty", "own goal", "extra time", or nothing.
  def goal_row_kind(goal)
    return "penalty" if goal.penalty?
    return "own goal" if goal.own_goal?

    "extra time" if goal.extra_time_first? || goal.extra_time_second?
  end

  # What a goal did to the score, in a few words.
  def goal_did(goal)
    before = goal.score_before
    after = [goal.score_after_goal_home, goal.score_after_goal_away]
    side = goal.scoring_team_id == goal.match.home_team_id ? 0 : 1
    lead_after = after[side] - after[1 - side]
    lead_before = before[side] - before[1 - side]
    return "Opened the scoring" if before.sum.zero?
    return "Levelled it" if lead_after.zero?
    return "Put #{(side.zero? ? goal.match.home_team : goal.match.away_team).name} ahead" if lead_before.zero?

    lead_before.positive? ? "Stretched the lead" : "Pulled one back"
  end

  # For screen readers: "The score became Spain 1, Argentina 0."
  def goal_score_said(goal)
    match = goal.match
    "The score became #{match.home_team.name} #{goal.score_after_goal_home}, #{match.away_team.name} #{goal.score_after_goal_away}."
  end

  # The scorer's nation: "🇪🇸 Spain". An own goal's scorer plays for the other side.
  def goal_scorer_nation(goal)
    team = goal.player.nationality_team
    team ? "#{team.flag_emoji} #{team.name}" : ""
  end
end
