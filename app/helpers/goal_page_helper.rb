# The page of one goal: what it did to the score, where it falls, its video, and the words of the
# lanes of goals like it.
module GoalPageHelper
  ORDINAL_WORDS = %w[zeroth first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth].freeze
  TYPE_WORDS = { "open_play" => "Open play", "penalty" => "Penalty", "free_kick" => "Free kick", "own_goal" => "Own goal" }.freeze
  TAG_WORDS = { "Counter Attack" => "Counter-attack" }.freeze
  # A tag as it reads after "Also": "Also from long range". The rest take "a": "Also a volley".
  TAG_PHRASES = { "Header from Cross" => "a header from a cross", "Long Range" => "from long range",
                  "Counter Attack" => "a counter-attack", "One-Two" => "a one-two" }.freeze
  STAGE_PHRASES = { "final" => "a final", "semi_final" => "a semi-final", "quarter_final" => "a quarter-final",
                    "round_of_16" => "the round of 16", "round_of_32" => "the round of 32",
                    "third_place_playoff" => "a match for third place", "group_stage" => "the group stage",
                    "second_group_stage" => "the second round" }.freeze

  # The chips under the scorer's name: the kind of goal, its tags, the part of the match.
  def goal_chips(goal)
    part = goal.extra_time_first? || goal.extra_time_second? ? "Extra time" : goal.period.humanize
    [TYPE_WORDS.fetch(goal.goal_type), *goal.goal_tags.sort_by(&:id).map { TAG_WORDS.fetch(it.name, it.name) }, part]
  end

  # What the goal did to the score, from the side it counted for: "Put Argentina back in front, 3–2."
  def goal_did_said(goal, goals)
    ours, theirs = from_side(goal, goal.score_before)
    return "Opened the scoring." if ours.zero? && theirs.zero?
    return went_ahead(goal, goals) if ours == theirs
    return levelled(goal, goals) if ours + 1 == theirs
    return "Pulled one back for #{goal.scoring_team.name}: #{goal_score(goal)}." if ours < theirs

    lead = ours + 1 - theirs
    lead == 2 ? "Doubled #{goal.scoring_team.name}’s lead." : "Stretched #{goal.scoring_team.name}’s lead to #{number_word(lead)}."
  end

  # "Argentina 3–2 France at 108′." An own goal first says whose it was.
  def goal_line_said(goal)
    match = goal.match
    line = "#{match.home_team.name} #{goal_score(goal)} #{match.away_team.name} at #{minute_mark(goal)}."
    return line unless goal.own_goal?

    "Own goal by #{goal.player.name} of #{goal.opponent_team.name}. It counts for #{goal.scoring_team.name}. #{line}"
  end

  # The banner's numbers: where the goal falls in its match, at its World Cup, among its scorer's goals.
  def goal_numbers(page)
    numbers = [page.in_match.one? ? ["Only", "goal of the match"] : [page.match_place.ordinalize, "of #{page.in_match.size} in the match"],
               [page.cup_place.ordinalize, "of #{page.cup_goals} at this World Cup"]]
    return numbers unless page.career_place

    numbers << (page.career.one? ? ["His only", "World Cup goal"] : [page.career_place.ordinalize, "of his #{page.career.size} World Cup goals"])
  end

  # "80′ Mbappé (pen)": a goal as a step or a crumb.
  def goal_label(goal)
    "#{minute_mark(goal)} #{short_name(goal.player.name)}#{' (pen)' if goal.penalty?}#{' (o.g.)' if goal.own_goal?}"
  end

  def goal_in_match_said(page, did)
    return "The only goal of the match. #{did}" if page.in_match.one?

    "The #{ORDINAL_WORDS.fetch(page.match_place, page.match_place.ordinalize)} of #{number_word(page.in_match.size)} goals. #{did}"
  end

  # "His 12th World Cup goal, and his 6th of 7 in 2022."
  def goal_career_said(page)
    return "His only World Cup goal." if page.career.one?

    in_cup = page.career.select { it.match.tournament_id == page.match.tournament_id }
    cup = ", and his #{(in_cup.index(page.goal) + 1).ordinalize} of #{in_cup.size} in #{page.match.tournament.year}" if in_cup.size > 1
    "His #{page.career_place.ordinalize} World Cup goal#{cup}."
  end

  # "Goal 12: 23′ (pen) against France, 2022 final": a tile of the scorer's goals, said in full.
  def goal_tile_said(goal, number)
    match = goal.match
    "Goal #{number}: #{minute_mark(goal)}#{' (pen)' if goal.penalty?} against #{goal.opponent_team.name}, #{match.tournament.year} #{stage_in_sentence(match)}"
  end

  # "Group F" keeps its capital; every other stage reads in lower case inside a sentence.
  def stage_in_sentence(match) = match.stage_name.sub(/\A(?!Group )\p{Lu}/, &:downcase)

  # "Opens on YouTube at 1:00": where the link goes, and whether it starts at the goal.
  def goal_video_said(link)
    at = format_seconds_as_hms(link.starts_at_seconds)
    place = video_source_label(link)
    return "Opens on #{place}" unless at

    video_link_url(link) == link.url ? "On #{place}, #{at} in" : "Opens on #{place} at #{at}"
  end

  # The match's own videos as chips: [link, words, what a screen reader hears]. A chip shows the
  # video's length where the archive has it, else where it plays.
  def match_video_chips(links)
    seen = Hash.new(0)
    links.map do |link|
      place = video_source_label(link)
      long = format_seconds_as_hms(link.video_duration_seconds)
      words = long || place
      seen[words] += 1
      [link, seen[words] > 1 ? "#{words} (#{seen[words]})" : words, "Match video on #{place}#{", #{long} long" if long}"]
    end
  end

  def lane_title(lane, page)
    match = page.match
    case lane.key
    when "tag" then "Also #{TAG_PHRASES.fetch(lane.tag.name) { "a #{lane.tag.name.downcase}" }}"
    when "type" then "Also a #{TYPE_WORDS.fetch(page.goal.goal_type).downcase} in #{STAGE_PHRASES.fetch(match.stage)}"
    when "own_goal" then "Also an own goal"
    when "group" then match.group_letter ? "Also in #{stage_in_sentence(match)}" : "Also in the #{stage_in_sentence(match)}"
    when "stage" then "Also in #{STAGE_PHRASES.fetch(match.stage)}"
    else "Also #{match.home_team.name} against #{match.away_team.name}"
    end
  end

  # Where a lane leads once it holds more than it shows: [url, words].
  def lane_link(lane, page)
    match = page.match
    case lane.key
    when "tag" then [goals_path(tag: lane.tag.slug), "See them all →"]
    when "type" then [goals_path(type_filter(page.goal).merge(stage: match.stage)), "See them all →"]
    when "own_goal" then [goals_path(kind: "og"), "See them all →"]
    when "group" then [tournament_path(match.tournament, anchor: "road"), "The whole #{match.group_letter ? 'group' : stage_in_sentence(match)} →"]
    when "stage" then [goals_path(stage: match.stage), "See them all →"]
    else [match_path(match, anchor: "meetings"), "All their meetings →"]
    end
  end

  def lane_count(lane)
    return pluralize(lane.total, "goal") if lane.total <= lane.goals.size

    "#{lane.goals.size} of #{number_with_delimiter(lane.total)}"
  end

  private

  # A [home, away] pair seen from the side the goal counted for: [ours, theirs].
  def from_side(goal, pair) = goal.scoring_team_id == goal.match.home_team_id ? pair : pair.reverse

  def goal_score(goal) = "#{goal.score_after_goal_home}–#{goal.score_after_goal_away}"

  def earlier(goal, goals) = goals.take_while { it != goal }

  def went_ahead(goal, goals)
    again = earlier(goal, goals).any? { ahead_after?(goal, it) }
    "Put #{goal.scoring_team.name} #{again ? 'back in front' : 'ahead'}, #{goal_score(goal)}."
  end

  # Was the goal's side ahead once that earlier goal went in?
  def ahead_after?(goal, before)
    ours, theirs = from_side(goal, [before.score_after_goal_home, before.score_after_goal_away])
    ours > theirs
  end

  def type_filter(goal) = goal.penalty? ? { kind: "pen" } : { type: goal.goal_type }

  # "Levelled the final again, at 3–3" when the side had come back level once before.
  def levelled(goal, goals)
    states = [[0, 0], *earlier(goal, goals).map { from_side(goal, [it.score_after_goal_home, it.score_after_goal_away]) }]
    again = states.each_cons(2).any? { |was, now| now.first == now.last && was.first < was.last }
    "Levelled #{goal.match.final? ? 'the final' : 'the match'}#{' again,' if again} at #{goal_score(goal)}."
  end
end
