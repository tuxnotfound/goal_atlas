module Records
  # The records a single match, player or World Cup holds: the most goals in a match, the biggest
  # win, the most goals one player scored in a match and at one World Cup, the youngest scorer,
  # the goals scored in the first minute, and the World Cups with the most goals. Own goals never
  # count toward a player. Where several share a record, the first named is the oldest; the rest
  # are named after it.
  class FindSinglesService < ApplicationService
    Single = Data.define(:kicker, :number, :unit, :name, :detail, :target)

    attr_reader :singles

    private

    def execute
      @singles = [most_goals_in_a_match, biggest_win, most_by_one_in_a_match, most_by_one_at_a_cup,
                  youngest_scorer, first_minute, highest_scoring_cup, most_goals_at_a_cup].compact
    end

    def most_goals_in_a_match
      best, *also = leaders(matches) { it.final_score.sum }
      return unless best

      Single.new(kicker: "Most goals in a match", number: best.final_score.sum, unit: "goals", name: line(best),
                 detail: ["#{best.stage_name}, #{best.tournament.year}", *also.map { "also #{line(it)} (#{it.tournament.year})" }].join("; "),
                 target: best)
    end

    def biggest_win
      # Of the wins by the same margin, the one with the most goals leads.
      best, *also = leaders(matches) { (it.final_score.first - it.final_score.last).abs }.sort_by { [-it.final_score.sum, it.date] }
      return unless best

      Single.new(kicker: "Biggest win", number: (best.final_score.first - best.final_score.last).abs, unit: "goals clear",
                 name: "#{line(best)} (#{best.tournament.year})", detail: also.any? ? "Also #{also.map { "#{line(it)} (#{it.tournament.year})" }.join(', ')}" : "",
                 target: best)
    end

    def most_by_one_in_a_match
      (player_id, match_id), count = leading(scorer_goals.group_by { [it.player_id, it.match_id] })
      return unless count

      match = matches.find { it.id == match_id }
      Single.new(kicker: "Most goals by a player in a match", number: count, unit: "goals", name: players[player_id].name,
                 detail: "#{line(match)}, #{match.tournament.year}", target: players[player_id])
    end

    def most_by_one_at_a_cup
      (player_id, year), count = leading(scorer_goals.group_by { [it.player_id, it.match.tournament.year] })
      return unless count

      player = players[player_id]
      Single.new(kicker: "Most goals by a player at one World Cup", number: count, unit: "goals", name: player.name,
                 detail: [player.nationality_team&.then { "#{it.flag_emoji} #{it.name}" }, year].compact.join(", "), target: player)
    end

    def youngest_scorer
      goal = scorer_goals.select { players[it.player_id].birth_date }.min_by { [it.match.date - players[it.player_id].birth_date, it.minute] }
      return unless goal

      years, days = age(players[goal.player_id].birth_date, goal.match.date)
      Single.new(kicker: "Youngest scorer", number: years, unit: "years, #{days} days", name: players[goal.player_id].name,
                 detail: "#{line(goal.match)}, #{goal.match.tournament.year}", target: goal)
    end

    def first_minute
      early = goals.select { it.minute == 1 && it.stoppage_time.nil? }
      latest = early.max_by { it.match.date }
      return unless latest

      Single.new(kicker: "Scored in the first minute", number: early.size, unit: early.one? ? "goal" : "goals",
                 name: "The latest: #{players[latest.player_id].name}", detail: "#{line(latest.match)}, #{latest.match.tournament.year}",
                 target: latest)
    end

    def highest_scoring_cup
      tournament, (played, scored) = cups.max_by { |_, (played, scored)| scored.fdiv(played) }
      return unless tournament

      Single.new(kicker: "Highest-scoring World Cup", number: format("%.2f", scored.fdiv(played)), unit: "goals a match",
                 name: "#{tournament.host_countries.to_sentence(last_word_connector: ' and ')} #{tournament.year}",
                 detail: "#{scored} goals in #{played} matches", target: tournament)
    end

    def most_goals_at_a_cup
      tournament, (played, scored) = cups.max_by { |_, (_, scored)| scored }
      return unless tournament

      Single.new(kicker: "Most goals at one World Cup", number: scored, unit: "goals",
                 name: "#{tournament.host_countries.to_sentence(last_word_connector: ' and ')} #{tournament.year}",
                 detail: "#{played} matches, #{format('%.2f', scored.fdiv(played))} a match", target: tournament)
    end

    # Everything level on the highest value, the oldest first.
    def leaders(list, &value)
      best = list.map(&value).max
      list.select { value.call(it) == best }.sort_by { [it.date, it.id] }
    end

    # The group with the most members, and how many; the oldest group wins a tie.
    def leading(groups)
      key, members = groups.max_by { |_, list| [list.size, -list.map { it.match.date.jd }.min] }
      [key, members&.size]
    end

    def age(born, day)
      years = day.year - born.year - ((day.month * 100) + day.day < (born.month * 100) + born.day ? 1 : 0)
      [years, (day - born.advance(years:)).to_i]
    end

    def line(match)
      home, away = match.final_score
      "#{match.home_team.name} #{home}–#{away} #{match.away_team.name}"
    end

    def matches
      @matches ||= Match.kept.where.not(result_type: :scheduled).includes(:home_team, :away_team, :tournament).order(:date, :id).to_a
    end

    def goals
      @goals ||= Goal.kept.where(match_id: matches.map(&:id)).includes(match: [:home_team, :away_team, :tournament]).to_a
    end

    def scorer_goals = @scorer_goals ||= goals.reject(&:own_goal?)

    def players
      @players ||= Player.where(id: goals.map(&:player_id).uniq).includes(:nationality_team).index_by(&:id)
    end

    # { tournament => [matches, goals] }
    def cups
      @cups ||= matches.group_by(&:tournament).transform_values { [it.size, it.sum { it.final_score.sum }] }
    end
  end
end
