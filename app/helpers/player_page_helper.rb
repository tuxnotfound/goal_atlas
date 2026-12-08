# The page of one player: the words of his banner, his World Cups, his goals at the one picked,
# his awards and standing, and the highlights.
module PlayerPageHelper
  EXITS = { "Champions" => "won it", "Runners-up" => "lost the final", "Final" => "reached the final", "Third place" => "finished third",
            "Fourth place" => "finished fourth", "Semi-finals" => "went out in the semi-finals", "Quarter-finals" => "went out in the quarter-finals",
            "Round of 16" => "went out in the round of 16", "Round of 32" => "went out in the round of 32",
            "Second group stage" => "went out in the second round", "Group stage" => "went out in the group stage" }.freeze
  ORDINAL_WORDS = %w[zeroth first second third fourth fifth sixth seventh eighth ninth tenth].freeze

  # "🇦🇷 Argentina · Forward · Born 24 June 1987", the nation a link to its page.
  def player_kicker(player)
    team = player.nationality_team
    nation = link_to("#{team.flag_emoji} #{team.name}", team_path(team.successor_team || team), class: "wc-pp-nation") if team
    safe_join([nation, player.position&.humanize, ("Born #{player.birth_date.strftime('%-d %B %Y')}" if player.birth_date)].compact, " · ")
  end

  # "Luis Suárez (Uruguay)" when another player has his name, so the two pages' titles differ.
  def player_title_name(player)
    team = player.nationality_team
    player.namesake? && team ? "#{player.name} (#{team.name})" : player.name
  end

  # The name as large as its longest word allows beside the face.
  def player_name_size(name) = "#{[104, (600 / (0.47 * name.split.map(&:length).max)).floor].min}px"

  # "World champion in 2022. 21 goals at six World Cups, second on the all-time list."
  def player_dek(page)
    titles = page.titles.map(&:year)
    at = page.cups.one? ? "the #{page.cups.first.year} World Cup" : "#{number_word(page.cups.size)} World Cups"
    said = []
    said << "World champion in #{titles.to_sentence(last_word_connector: ' and ')}." if titles.any?
    said << (page.goals.any? ? "#{pluralize(page.goals.size, 'goal')} at #{at}#{standing_said(page)}" : at_cups_said(page, at))
    said.join(" ")
  end

  # The banner's numbers: World Cups, goals, awards, shootout kicks.
  def player_numbers(page)
    awards = page.awards.size
    [[page.cups.size, page.cups.one? ? "World Cup" : "World Cups"],
     ([page.goals.size, page.goals.one? ? "goal" : "goals"] if page.goals.any?),
     ([awards, awards == 1 ? "award" : "awards"] if awards.positive?),
     (["#{page.kicks.count(&:was_scored)}/#{page.kicks.size}", "shootout kicks scored"] if page.kicks.any?)].compact
  end

  def player_age_at(player, date)
    return unless player.birth_date && date

    born = player.birth_date
    date.year - born.year - (date.month * 100 + date.day < born.month * 100 + born.day ? 1 : 0)
  end

  # Awards in the order the team page's cabinet keeps: the balls, the glove, the young player, the boots.
  def awards_in_order(awards)
    order = Teams::FindPeopleService::CABINET
    awards.sort_by { [order.index(it.award_type) || order.size, it.tournament_id] }
  end

  # "Champions", "Quarter-finals", "Second round": how far his team went.
  def cup_finish_said(cup) = cup.finish&.finish_label.to_s.sub("Second group stage", "Second round")

  # "Scored in the shootout against Netherlands and France."
  def cup_kicks_said(cup)
    scored, missed = cup.kicks.partition(&:was_scored)
    [("Scored in the shootout against #{kick_opponents(scored)}." if scored.any?),
     ("Missed in the shootout against #{kick_opponents(missed)}." if missed.any?)].compact.join(" ")
  end

  # "Argentina went out in the quarter-finals in 2010. He did not score."
  def cup_none_said(cup, team)
    "#{team&.name || 'His team'} #{EXITS.fetch(cup.finish&.finish_label.to_s, 'played')} in #{cup.year}. He did not score."
  end

  # "Group C · Penalty · Rebound · Made it 1–0": a goal of his in the panel, his side's score first.
  def player_goal_sub(goal)
    match = goal.match
    after = [goal.score_after_goal_home, goal.score_after_goal_away]
    after.reverse! unless goal.scoring_team_id == match.home_team_id
    [match.stage_name, GoalPageHelper::TYPE_WORDS.fetch(goal.goal_type), *goal.goal_tags.sort_by(&:id).map { GoalPageHelper::TAG_WORDS.fetch(it.name, it.name) },
     "Made it #{after.join('–')}"].join(" · ")
  end

  def honours_title(page, awards)
    return "Awards and records" if awards && page.board

    awards ? "Awards" : "Among the scorers"
  end

  # "1 World Cup won · 5 awards · 21 goals"
  def honours_kicker(page)
    [(pluralize(page.titles.size, "World Cup") + " won" if page.titles.any?), (pluralize(page.awards.size, "award") if page.awards.any?),
     (pluralize(page.goals.size, "goal") if page.goals.any?)].compact.join(" · ")
  end

  def honours_dek(page, awards)
    where = page.board&.all_time ? "among every scorer." : "for #{page.team&.name}."
    [("Every award he won at a World Cup." if awards), ("#{awards ? 'And where' : 'Where'} his goals put him #{where}" if page.board)].compact.join(" ")
  end

  # "Only Kylian Mbappé has scored more." Under the podium he stands on.
  def board_foot(page, player)
    steps = page.board.steps
    mine = steps.index { it.holders.include?(player) }
    sharing = steps[mine].holders - [player]
    where = page.board.all_time ? "on the all-time list" : "for #{page.team.name}"
    return "He shares #{ORDINAL_WORDS[mine + 1]} #{where} with #{sharing.map(&:name).to_sentence(last_word_connector: ' and ')}." if sharing.any?
    return lead_said(steps) if mine.zero?
    return "Only #{steps.first.holders.first.name} has scored more#{" for #{page.team.name}" unless page.board.all_time}." if mine == 1 && steps.first.holders.one?

    "#{ORDINAL_WORDS[mine + 1].capitalize} #{where}."
  end

  # A highlight's words and link: [kicker, title, detail, url].
  def highlight_said(highlight, page)
    goals = highlight.goals
    case highlight.kind
    when "first" then [goal_context(goals.first), page.goals.one? ? "His World Cup goal" : "His first World Cup goal", minute_and_age(goals.first, page), goal_path(goals.first)]
    when "final" then [goal_context(goals.first), final_said(goals), "#{minutes_said(goals)}.", goal_path(goals.first)]
    when "many" then [goal_context(goals.first), goals.size == 3 ? "A hat-trick" : "#{number_word(goals.size).capitalize} goals in a match", "#{minutes_said(goals)}.", goal_path(goals.first)]
    when "best" then best_said(highlight.cup, page)
    else [goal_context(goals.first), "His latest World Cup goal", minute_and_age(goals.first, page), goal_path(goals.first)]
    end
  end

  private

  def kick_opponents(kicks)
    kicks.map { |kick| kick.match.home_team_id == kick.team_id ? kick.match.away_team : kick.match.home_team }.map(&:name).uniq
         .to_sentence(last_word_connector: " and ")
  end

  def standing_said(page)
    rank = page.all_time.rank
    return ", more than anyone else." if rank == 1
    return ", #{ORDINAL_WORDS[rank]} on the all-time list." if rank && rank <= 10
    return ", more than anyone else for #{page.team.name}." if page.for_team&.rank == 1

    "."
  end

  def at_cups_said(page, at)
    return "At #{at}." if page.cups.one?

    "At #{at}: #{page.cups.map(&:year).to_sentence(last_word_connector: ' and ')}."
  end

  def lead_said(steps)
    return "No one else has scored." unless steps[1]

    "#{number_word(steps[0].count - steps[1].count).capitalize} more than #{steps[1].holders.map(&:name).to_sentence(last_word_connector: ' and ')}."
  end

  # "2006 · Group C · Argentina 6–0 Serbia and Montenegro"
  def goal_context(goal)
    match = goal.match
    "#{match.tournament.year} · #{match.stage_name} · #{match.home_team.name} #{match.final_score.join('–')} #{match.away_team.name}"
  end

  def minutes_said(goals) = goals.map { "#{minute_mark(it)}#{' (pen)' if it.penalty?}" }.to_sentence(last_word_connector: " and ")

  def minute_and_age(goal, page)
    age = player_age_at(page.player, goal.match.date)
    "#{minutes_said([goal])}.#{" He was #{age}." if age}"
  end

  def final_said(goals)
    return "A hat-trick in the final" if goals.size >= 3

    goals.size == 2 ? "Twice in the final" : "Scored in the final"
  end

  def best_said(cup, page)
    age = player_age_at(page.player, cup.record.tournament.start_date)
    detail = "#{page.team&.name || 'His team'} #{EXITS.fetch(cup.finish&.finish_label.to_s, 'played')}.#{" He was #{age}." if age}"
    ["His best World Cup", "#{number_word(cup.goals.size).capitalize} goals in #{cup.year}", detail, tournament_path(cup.record.tournament)]
  end
end
