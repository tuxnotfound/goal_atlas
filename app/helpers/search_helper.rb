# Words and links for the search page's results.
module SearchHelper
  KIND_LABELS = { nil => "Everything", "teams" => "Teams", "players" => "Players", "cups" => "World Cups",
                  "matches" => "Matches", "grounds" => "Stadiums" }.freeze
  TRIES = ["Maradona", "Brazil", "1998", "Wembley", "Argentina Germany"].freeze

  # "122 results for “brazil”", or what to do next.
  def search_said(search)
    typed = search.q.to_s.strip
    return "Players, nations, World Cups and stadiums, all in one box." if typed.empty?
    return "Keep typing: two letters at least." unless search.ready?
    return "Nothing for “#{typed}”." unless search.found?

    "#{pluralize(number_with_delimiter(search.total), 'result')} for “#{typed}”"
  end

  # The kind chips: [label, count, only] for every kind with a result, Everything first.
  def search_kinds(search)
    [[KIND_LABELS[nil], search.total, nil]] +
      search.counts.select { |_, count| count.positive? }.map { |kind, count| [KIND_LABELS[kind], count, kind] }
  end

  def search_show?(search, kind) = (search.kind.nil? || search.kind == kind) && search.counts[kind].positive?

  # "6 teams", or "12 of 25. Type more to narrow them."
  def search_count(search, kind, noun)
    shown = kind == "players" ? search.players.size : [search.counts[kind], Archive::SearchService::SHOWN[kind]].min
    count = search.counts[kind]
    count > shown ? "#{shown} of #{number_with_delimiter(count)}. Type more to narrow them." : pluralize(count, noun)
  end

  def search_matches_count(search)
    matches = pluralize(number_with_delimiter(search.counts["matches"]), "match", plural: "matches")
    search.meetings.positive? ? "#{pluralize(search.meetings, 'meeting')} first, of #{matches}" : matches
  end

  # A nation's card line: "23 World Cups · 5 titles", or who carries its record now.
  def nation_card_line(team, facts)
    successor = team.successor_team
    return "Counted with #{successor.name}" if successor

    nation = facts.nations[team.id]
    return "" unless nation

    "#{pluralize(nation.world_cups, 'World Cup')} · #{nation.titles.positive? ? pluralize(nation.titles, 'title') : 'no title'}"
  end

  def player_card_line(player)
    [player.nationality_team&.then { "#{it.flag_emoji} #{it.name}" }, player.position&.humanize].compact.join(" · ")
  end

  def player_card_numbers(player, facts)
    goals = facts.player_goals[player.id].to_i
    cups = facts.player_cups[player.id].to_i
    [pluralize(goals, "goal"), (pluralize(cups, "World Cup") if cups.positive?)].compact.join(" · ")
  end

  def search_card_grid(count) = { 1 => "is-1", 2 => "is-2", 4 => "is-2" }.fetch(count, "is-3")
end
