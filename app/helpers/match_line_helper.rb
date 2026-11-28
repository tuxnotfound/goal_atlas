# The match page's line, minute by minute: kick-off on the left, the home side's goals above the
# line and the away side's below, a band along it for who led and by how much, the moments to
# jump to, and the shootout by round. A goal's place on the line is its minute, and a minute added
# at the end of a half moves it a little further, never into the next half.
module MatchLineHelper
  LIFT = 48       # how far a goal's face stands from the line
  LIFT_STEP = 132 # one more step for each goal close before it on the same side
  CLOSE = 9       # minutes: goals closer than this on one side stack
  BODY = 156      # room for a face, its minute and its words
  LEAD_STEP = 18  # pixels of band for each goal of the lead

  Mark = Data.define(:goal, :place, :up, :level)
  Moment = Data.define(:key, :label, :at, :kicks)
  Lead = Data.define(:from, :to, :margin)
  Round = Data.define(:number, :home, :away, :run)

  def extra_time?(match) = match.after_extra_time? || match.after_penalties?

  # The line's length in minutes: room after the 90th, or after the 120th, for added time.
  def line_span(match) = extra_time?(match) ? 123 : 93

  def line_place(goal, match)
    added = goal.stoppage_time.to_i
    return goal.minute.to_f if added.zero?

    room = [goal.minute == 90 && !extra_time?(match), goal.minute == 120].any? ? 2.9 : 0.95
    goal.minute + (room * added / (added + 2.0))
  end

  def line_marks(match, goals)
    last = {}
    goals.map do |goal|
      up = goal.scoring_team_id == match.home_team_id
      place = line_place(goal, match)
      before = last[up]
      level = before && place - before[:place] < CLOSE ? before[:level] + 1 : 0
      last[up] = { place:, level: }
      Mark.new(goal:, place:, up:, level:)
    end
  end

  # Where the line sits in its box: room above it for the home side's stacked goals.
  def line_axis(marks) = LIFT + (marks.select(&:up).map(&:level).max.to_i * LIFT_STEP) + BODY

  def line_height(marks) = line_axis(marks) + 2 + LIFT + (marks.reject(&:up).map(&:level).max.to_i * LIFT_STEP) + BODY + 30

  def line_pct(minutes, span) = "#{(minutes * 100.0 / span).round(3)}%"

  # "mk-up is-r": which side of the line, and leaning inward near either end.
  def mark_classes(mark, span)
    ["wc-mk", mark.up ? "is-up" : "is-down", mark_edge(mark, span)].compact.join(" ")
  end

  def mark_edge(mark, span)
    return "is-r" if mark.place >= span - 6

    "is-l" if mark.place <= 3
  end

  def mark_lift(mark) = LIFT + (mark.level * LIFT_STEP)

  def line_moments(match, rounds)
    span = line_span(match)
    list = [Moment.new(key: "ko", label: "Kick-off", at: 0, kicks: 0), Moment.new(key: "ht", label: "Half-time", at: 45.99, kicks: 0)]
    list << Moment.new(key: "ft", label: "Full time", at: extra_time?(match) ? 90.99 : span, kicks: 0)
    list << Moment.new(key: "aet", label: "Extra time", at: span, kicks: 0) if extra_time?(match)
    list << Moment.new(key: "pens", label: "Penalties", at: span, kicks: rounds.size) if rounds.any?
    list
  end

  # The score when the clock reached a place on the line: [home, away].
  def score_at(marks, at)
    last = marks.select { it.place <= at }.last
    last ? [last.goal.score_after_goal_home, last.goal.score_after_goal_away] : [0, 0]
  end

  # The bands under the line: the halves, and extra time when it was played.
  def line_bands(match)
    span = line_span(match)
    bands = [["First half", 0, 45.99, "is-first"], ["Second half", 45.99, extra_time?(match) ? 90.99 : span, nil]]
    bands << ["Extra time", 90.99, span, "is-et"] if extra_time?(match)
    bands
  end

  def line_ticks(match)
    extra_time?(match) ? [0, 45, 90, 105, 120] : [0, 45, 90]
  end

  # The band of the lead: a step for each stretch one side was ahead, as tall as the margin.
  def line_lead(marks, span)
    marks.each_with_index.filter_map do |mark, index|
      to = marks[index + 1]&.place || span
      margin = mark.goal.score_after_goal_home - mark.goal.score_after_goal_away
      Lead.new(from: mark.place, to:, margin:) unless margin.zero? || to <= mark.place
    end
  end

  # "Argentina ahead by 1" where the stretch is long enough to say it, "+1" where it is not.
  def lead_label(lead, match)
    length = lead.to - lead.from
    return "" if length < 6
    return "+#{lead.margin.abs}" if length < 14

    "#{(lead.margin.positive? ? match.home_team : match.away_team).name} ahead by #{lead.margin.abs}"
  end

  # The shootout by round: the home side's kick and the away side's, and the score after both.
  # The archive does not record who kicked first, so the page claims no order inside a round.
  def shootout_rounds(match, kicks)
    home = kicks.select { it.team_id == match.home_team_id }
    away = kicks.reject { it.team_id == match.home_team_id }
    (1..[home.size, away.size].max).map do |number|
      run = [home.first(number).count(&:was_scored), away.first(number).count(&:was_scored)]
      Round.new(number:, home: home[number - 1], away: away[number - 1], run:)
    end
  end

  # The kick that settled it: the winners' last.
  def winning_kick(match, rounds)
    winners_home = match.winner_team_id == match.home_team_id
    rounds.map { winners_home ? it.home : it.away }.compact.last
  end

  def kick_verdict(kick)
    return "Scored" if kick.was_scored

    kick.notes.present? ? "Missed, #{kick.notes}" : "Missed"
  end
end
