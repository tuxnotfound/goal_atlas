# The match row the lists share: when and where, the two sides around the score, the goals on a
# line, the videos. The goal line gives each side a lane from kick-off to the final whistle on one
# scale for every row, so a match that went to extra time draws a longer lane.
module MatchRowsHelper
  REGULAR = 94 # minutes on the line: ninety and room for added time
  EXTRA = 124  # with extra time
  ADDED_STEP = 0.45 # how far past its minute an added-time goal sits, a minute of added time
  ADDED_MAX = 8

  GoalDot = Data.define(:goal, :left, :classes, :tip)

  # "2014 · Final" in a list without World Cup headings, "Final" under one.
  def match_row_when(match, flat:)
    flat ? "#{match.tournament.year} · #{match.stage_name}" : match.stage_name
  end

  # "Sun 13 Jul · Rio de Janeiro"
  def match_row_date(match)
    [match.date.strftime("%a %-d %b"), match.stadium&.city].compact.join(" · ")
  end

  # "after extra time", "pens 4–3", or nothing.
  def match_row_note(match)
    return "pens #{match.home_penalties}–#{match.away_penalties}" if match.after_penalties?

    "after extra time" if match.after_extra_time?
  end

  # A side's class: the winner lit, the loser dimmed, both plain after a draw.
  def match_side_class(match, team)
    return "" unless match.winner_team_id

    match.winner_team_id == team&.id ? "is-won" : "is-lost"
  end

  # W, D or L for the team the list follows. Nil when it follows none.
  def match_result_mark(match, family)
    return unless family

    return %w[D is-d Drew] if match.winner_team_id.nil?

    family.include?(match.winner_team_id) ? %w[W is-w Won] : %w[L is-l Lost]
  end

  def match_line_class(match) = match.regulation? ? "wc-gl" : "wc-gl is-et"

  def goal_dots(match, team)
    span = match.regulation? ? REGULAR : EXTRA
    match.goals_in_order.select { it.scoring_team_id == team&.id }.map do |goal|
      at = goal.minute + ([goal.stoppage_time.to_i, ADDED_MAX].min * ADDED_STEP)
      left = ([at, span - 0.5].min * 100.0 / span).round(2)
      GoalDot.new(goal:, left: "#{left}%", classes: ["wc-gl-dot", dot_kind(goal), dot_edge(left)].compact.join(" "), tip: dot_tip(goal))
    end
  end

  # "Goals: Messi 23′ (pen) for Argentina, …", for screen readers, who cannot see the line.
  def match_goals_said(match)
    return "No goals." if match.goals_in_order.empty?

    said = match.goals_in_order.map do |goal|
      team = goal.scoring_team_id == match.home_team_id ? match.home_team : match.away_team
      "#{goal.player.name} #{minute_mark(goal)}#{kind_words(goal)} for #{team.name}"
    end
    "Goals: #{said.join(', ')}."
  end

  # How many of a match's goals have a video you can watch here: "3", or "2 of 4". Nil for none.
  def match_videos(match)
    total = match.goals_in_order.size
    seen = match.goals_in_order.count(&:video_validated?)
    return if seen.zero?

    seen == total ? [seen.to_s, "Video of every goal"] : ["#{seen} of #{total}", "Video of #{seen} of #{total} goals"]
  end

  def minute_mark(goal) = goal.stoppage_time ? "#{goal.minute}+#{goal.stoppage_time}′" : "#{goal.minute}′"

  private

  def dot_kind(goal)
    return "is-pen" if goal.penalty?

    "is-og" if goal.own_goal?
  end

  # A tip near either end of the line leans inward, so it stays on the page.
  def dot_edge(left)
    return "is-end" if left > 62

    "is-start" if left < 30
  end

  def dot_tip(goal)
    "#{minute_mark(goal)} · #{goal.player.name}#{kind_words(goal)} · #{goal.score_after_goal_home}–#{goal.score_after_goal_away}"
  end

  def kind_words(goal)
    return " (pen)" if goal.penalty?

    " (own goal)" if goal.own_goal?
  end
end
