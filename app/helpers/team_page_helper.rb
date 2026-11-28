# The page of one nation: the words of its banner, its ladder of World Cups, the World Cup picked,
# its scorers and its old rivals.
module TeamPageHelper
  CONFEDERATIONS = { "uefa" => "UEFA", "conmebol" => "CONMEBOL", "concacaf" => "CONCACAF", "afc" => "AFC", "caf" => "CAF", "ofc" => "OFC" }.freeze
  RUNG_LABELS = { "champions" => "Champions", "final" => "Final", "semis" => "Semi-finals", "last8" => "Last 8",
                  "last16" => "Last 16", "last32" => "Last 32", "group" => "Group stage" }.freeze
  RESULT_WORDS = { "W" => "Won", "D" => "Drew", "L" => "Lost" }.freeze
  TIMES = { 1 => "once", 2 => "twice" }.freeze
  BEST_PHRASES = { "semis" => "the semi-finals", "last8" => "the last eight", "last16" => "the last 16", "last32" => "the last 32" }.freeze

  # "CONMEBOL · 19 World Cups, 1930 to 2026"
  def team_kicker(team, page)
    years = page.played_years
    played = years.one? ? "One World Cup, #{years.first}" : "#{years.size} World Cups, #{years.first} to #{years.last}" if years.any?
    [CONFEDERATIONS[team.confederation], played].compact.join(" · ")
  end

  # "World champions three times. Runners-up four times, in 1930, 1990, 2014 and 2026."
  def team_dek(page)
    titles = page.titles.map { it.record.tournament.year }
    finals = page.finals_lost.map { it.record.tournament.year }
    said = []
    said << (titles.one? ? "World champions in #{titles.first}." : "World champions #{times(titles.size)}.") if titles.any?
    said << (finals.one? ? "Runners-up in #{finals.first}." : "Runners-up #{times(finals.size)}, in #{finals.to_sentence(last_word_connector: ' and ')}.") if finals.any?
    said << best_finish(page) if said.empty? && page.cups.any?
    said.join(" ")
  end

  # "19 played · 3 won · 4 finals lost"
  def ladder_kicker(page)
    ["#{page.cups.size} played", ("#{page.titles.size} won" if page.titles.any?),
     (pluralize(page.finals_lost.size, "final") + " lost" if page.finals_lost.any?)].compact.join(" · ")
  end

  # A column's cells, top to bottom: [classes, mark]. Filled up to where the World Cup ended.
  def ladder_cells(cup, rungs)
    reached = rungs.index(cup.rung)
    rungs.each_with_index.map do |rung, index|
      top = index == reached
      classes = ["wc-tp-cell", ("is-in" if index <= reached), ("is-top" if top), ("is-won" if top && rung == "champions")]
      [classes.compact.join(" "), (top && rung == "champions" ? "★" : "")]
    end.reverse
  end

  def rung_label(rung) = RUNG_LABELS.fetch(rung)

  # "Champions", "Quarter-finals", "Second round".
  def cup_finish(cup) = cup.record.finish_label.sub("Second group stage", "Second round")

  # "1986, Mexico: Champions. 7 matches, 6 won."
  def cup_said(cup)
    record = cup.record
    "#{record.tournament.year}, #{record.tournament.host_countries.join(', ')}: #{cup_finish(cup)}. " \
      "#{pluralize(record.matches_played, 'match', plural: 'matches')}, #{record.wins} won."
  end

  # A match of the World Cup picked, from the team's side: [score, result words, result class, said].
  def cup_row(match, family)
    score = from_team(match.final_score, match, family)
    pens = from_team([match.home_penalties, match.away_penalties], match, family) if match.after_penalties?
    result = result_letter(match, family)
    words = pens ? "#{RESULT_WORDS[result]} #{pens.join('–')} p" : "#{RESULT_WORDS[result]}#{' aet' if match.after_extra_time?}"
    after = pens ? ", #{pens.join('–')} on penalties" : (" after extra time" if match.after_extra_time?)
    said = "#{match.stage_name}: #{RESULT_WORDS[result].downcase} #{score.join('–')} against #{opponent_of(match, family).name}#{after}"
    [score.join("–"), words, "is-#{result.downcase}", said]
  end

  def opponent_of(match, family) = family.include?(match.home_team_id) ? match.away_team : match.home_team

  # "Top scorer, 7 goals" or "Top scorers, 2 goals each".
  def cup_top_said(players, goals)
    "#{players.one? ? 'Top scorer' : 'Top scorers'}, #{pluralize(goals, 'goal')}#{' each' unless players.one?}"
  end

  # "2006 to 2026", or one year.
  def years_span(years) = years.size == 1 ? years.first.to_s : "#{years.first} to #{years.last}"

  # "Lionel Messi has 21 World Cup goals, more than twice anyone else for Argentina."
  def people_dek(team, people)
    return "No player has scored for #{team.name} at a World Cup." if people.scorers.empty?

    first, second = people.scorers.chunk_while { |one, two| one.goals == two.goals }.first(2)
    goals = first.first.goals
    return "#{names_of(first)} have #{pluralize(goals, 'World Cup goal')} each, the most for #{team.name}." if first.size > 1

    margin = second && goals > second.first.goals * 2 ? "more than twice anyone else" : "the most"
    "#{first.first.player.name} has #{pluralize(goals, 'World Cup goal')}, #{margin} for #{team.name}."
  end

  # "Diego Maradona and Guillermo Stábile scored eight each, so they share third."
  def podium_foot(podium)
    places = %w[first second third]
    podium.each_with_index.filter_map do |tier, index|
      next if tier.holders.one?

      "#{tier.holders.map(&:name).to_sentence(last_word_connector: ' and ')} scored #{number_word(tier.count)} each, so they share #{places[index]}."
    end.join(" ")
  end

  # "Germany eight times, three of them finals. Nigeria five times, and Argentina won all five."
  def rivals_dek(team, rivals)
    first = rivals.first
    finals = first.matches.count(&:final?)
    said = ["#{first.team.name} #{times(first.matches.size)}#{", #{finals == 1 ? 'one of them a final' : "#{number_word(finals)} of them finals"}" if finals.positive?}."]
    clean = rivals.drop(1).find { it.matches.size >= 3 && [it.won, it.lost].include?(it.matches.size) }
    said << "#{clean.team.name} #{times(clean.matches.size)}, and #{team.name} #{clean.won.positive? ? 'won' : 'lost'} all #{number_word(clean.matches.size)}." if clean
    said.join(" ")
  end

  # "8 meetings · 3 finals"
  def rival_played(rival)
    finals = rival.matches.count(&:final?)
    [pluralize(rival.matches.size, "meeting"), (pluralize(finals, "final") if finals.positive?)].compact.join(" · ")
  end

  # "Last met: 2014, final" and "Argentina lost 0–1 after extra time."
  def rival_last(team, rival)
    match = rival.matches.last
    family = team.family_ids
    score = from_team(match.final_score, match, family).join("–")
    head = "Last met: #{match.tournament.year}, #{match.group_stage? ? 'group stage' : stage_in_sentence(match)}"
    return [head, "#{team.name} #{result_verb(match, family)} #{score} after extra time."] if match.after_extra_time?
    return [head, "#{team.name} #{result_verb(match, family)} #{score}."] unless match.after_penalties?

    pens = from_team([match.home_penalties, match.away_penalties], match, family).join("–")
    [head, "#{team.name} #{result_verb(match, family)} #{pens} on penalties after #{score}."]
  end

  private

  def times(count) = TIMES.fetch(count) { "#{number_word(count)} times" }

  def names_of(scorers) = scorers.map { it.player.name }.to_sentence(last_word_connector: " and ")

  # "Their best: the last eight, in 1994 and 2022."
  def best_finish(page)
    top = page.cups.max_by { page.rungs.index(it.rung) }
    years = page.cups.select { it.rung == top.rung }.map { it.record.tournament.year }
    return "Out in the group stage #{years.one? ? 'at their one World Cup' : 'every time'}." if top.rung == "group"

    "Their best: #{BEST_PHRASES.fetch(top.rung)}, in #{years.to_sentence(last_word_connector: ' and ')}."
  end

  def from_team(pair, match, family) = family.include?(match.home_team_id) ? pair : pair.reverse

  def result_letter(match, family)
    return "D" if match.winner_team_id.nil?

    family.include?(match.winner_team_id) ? "W" : "L"
  end

  def result_verb(match, family) = { "W" => "won", "D" => "drew", "L" => "lost" }.fetch(result_letter(match, family))
end
