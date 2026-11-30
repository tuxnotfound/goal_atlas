# Markup for the road on a World Cup's page: the group cards and match tiles that share one
# arena. Tournaments::BuildRoadService places them; these helpers turn a card or tile into the
# classes, words and custom properties the stylesheet and the road controller read.
module RoadHelper
  STAGE_NAMES = { "round_of_32" => "Round of 32", "round_of_16" => "Round of 16", "quarter_final" => "Quarter-final",
                  "semi_final" => "Semi-final", "final" => "Final" }.freeze
  PARTICLES = %w[da de del della der di do dos du el la le van von ter ten bin ben al].freeze
  SUFFIXES = %w[júnior junior jr jr. filho neto sobrinho].freeze

  def unit_style(rect, zoom)
    left, top, width, height = rect.map { (it * 100).round(4) }
    "left: #{left}%; top: #{top}%; width: #{width}%; height: #{height}%; --z: #{zoom}"
  end

  def tile_classes(tile, first_stage)
    ["wc-mt", "is-#{tile.layout}", ("is-off" unless tile.stage == first_stage), ("is-third" if tile.third),
     ("is-final" if tile.stage == "final" && !tile.third), ("is-mirror" if tile.mirror)].compact.join(" ")
  end

  # "Round of 16 · 3 Dec"; bigger tiles add the stadium, and the final spells out its month.
  def tile_kicker(tile)
    match = tile.match
    name = tile.third ? "Third place" : STAGE_NAMES[tile.stage]
    return "#{name} · walkover" unless match

    date = match.date.strftime(tile.stage == "final" && !tile.third ? "%-d %B" : "%-d %b")
    [name, date, (match.stadium&.name if tile.depth < 3 || tile.third)].compact.join(" · ")
  end

  # The two sides of a tile, home first: the team (nil while a slot waits for one), its label,
  # its score after extra time, whether it won, and its scorers.
  def tile_sides(tile, goals_by_match)
    return [{ team: tile.bye, label: tile.bye.name, score: nil, win: true, goals: [], side: "home" }] if tile.bye

    match = tile.match
    goals = goals_by_match.fetch(match.id, [])
    [[match.home_team, match.home_label, match.home_score_after_extra_time || match.home_score, "home"],
     [match.away_team, match.away_label, match.away_score_after_extra_time || match.away_score, "away"]].map do |team, label, score, side|
      { team:, label:, score: (score unless match.scheduled?), win: team && match.winner_team_id == team.id,
        goals: team ? goal_entries(goals, team) : [], side: }
    end
  end

  # One entry per scorer: "Mbappé 80′ (pen), 81′"; an own goal is credited to the side it helped.
  def goal_entries(goals, team)
    goals.select { it.scoring_team_id == team.id }.group_by { [it.player, it.own_goal?] }.map do |(player, own), list|
      minutes = list.map { goal_minute(it) + (it.goal_type == "penalty" ? " (pen)" : "") }.join(", ")
      { player:, own:, label: "#{short_name(player.name)}#{' (o.g.)' if own} #{minutes}",
        title: "#{player.name}#{', own goal' if own}: #{minutes}" }
    end
  end

  # The name a scorer goes by on a tile: the surname, with its particle (Di María, van Persie)
  # or suffix (Vinícius Júnior). A two-word East Asian name keeps its family name, which comes
  # first (Paik Seung-ho). The tile's tooltip always has the full name.
  def short_name(name)
    words = name.split
    return name if words.one?
    return words.first if words.size == 2 && words.last.match?(/\A\p{Lu}\p{Ll}+-\p{Ll}+\z/)
    return words.last(2).join(" ") if SUFFIXES.include?(words.last.downcase) || PARTICLES.include?(words[-2].downcase)

    words.last
  end

  def goal_minute(goal) = goal.stoppage_time ? "#{goal.minute}+#{goal.stoppage_time}′" : "#{goal.minute}′"

  def tile_note(tile)
    return "Through on a walkover" if tile.bye

    match = tile.match
    if match.home_penalties
      winner = match.winner_team_id == match.home_team_id ? match.home_label : match.away_label
      shootout = "#{winner} won #{[match.home_penalties, match.away_penalties].sort.reverse.join('–')} on penalties"
      tile.depth >= 3 ? shootout : "After extra time · #{shootout}"
    elsif match.after_extra_time?
      "After extra time"
    end
  end

  # A face cut from a World Cup's sprite, or the player's initials when there is no portrait.
  def sprite_face(sheet, player, css)
    index = sheet&.tile(player.slug)
    return tag.span(initials(player.name), class: "#{css} wc-initials") unless index

    tag.span(class: "#{css} wc-face", style: sprite_style(sheet, index))
  end

  def group_title(group) = group.letter.present? ? "Group #{group.letter}" : "Final round"

  def goal_difference(row)
    difference = row[:gf] - row[:ga]
    difference.positive? ? "+#{difference}" : difference.to_s.sub("-", "−")
  end

  # What the line under the arena says at each stage, where it says something true of every
  # World Cup that has that stage.
  def stage_notes(road)
    road.stages.to_h do |stage|
      cards = road.cards.select { it.stage == stage.key }
      [stage.key, cards.any? ? group_note(cards) : knockout_note(stage, road)]
    end
  end

  def road_team_names(road)
    teams = road.cards.flat_map { it.group.rows.map { |row| row[:team] } } +
            road.tiles.flat_map { [it.bye, it.match&.home_team, it.match&.away_team] }
    teams.compact.uniq.to_h { [it.id, it.name] }
  end

  private

  def group_note(cards)
    through = cards.map { it.group.rows.count { |row| row[:advanced] } }
    return "" if cards.one? && cards.first.group.letter.blank?
    return "The winner of each group went through." if through.all?(1)
    return "The top two of each group went through." if through.all?(2)

    thirds = through.sum - (2 * cards.size)
    thirds.positive? ? "The top two of each group and the #{number_word(thirds)} best third-placed teams went through." : ""
  end

  def knockout_note(stage, road)
    return "" unless stage.key == "semi_final" && road.tiles.any?(&:third)

    "The two losers played each other for third place."
  end
end
