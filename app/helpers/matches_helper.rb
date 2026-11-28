module MatchesHelper
  # Formats the clock time of a goal: e.g. "23'", "90+11'", "117+3' ET"
  def goal_minute_label(goal)
    base = goal.stoppage_time ? "#{goal.minute}+#{goal.stoppage_time}'" : "#{goal.minute}'"
    case goal.period
    when "extra_time_first", "extra_time_second"
      "#{base} ET"
    else
      base
    end
  end

  # What the matches list holds: "1,068 matches · 3,028 goals · 2.84 a match", or, following a
  # team, its record: "121 matches · 76 won, 19 drawn, 26 lost · 248 scored, 139 conceded".
  def matches_tally(list)
    matches = pluralize(number_with_delimiter(list.count), "match", plural: "matches")
    matches += " at #{list.ground.name}" if list.ground
    return "#{matches} · #{pluralize(number_with_delimiter(list.goals), 'goal')}" if list.count.zero?

    record = list.record
    return "#{matches} · #{record.won} won, #{record.drawn} drawn, #{record.lost} lost · #{record.scored} scored, #{record.conceded} conceded" if record

    "#{matches} · #{pluralize(number_with_delimiter(list.goals), 'goal')} · #{format('%.2f', list.goals.fdiv(list.count))} a match"
  end
end
