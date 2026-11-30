module Tournaments
  # The World Cups index: one row per World Cup, newest first, with its goals, its top scorers
  # and how many of its goals have a video you can watch here; and the nations that won it. A
  # title won under an earlier name (West Germany) counts for the nation today (Germany).
  class ListService < ApplicationService
    Edition = Data.define(:tournament, :goals, :watchable, :top_goals, :top_scorers)
    Champion = Data.define(:team, :titles) # titles: [Tournament], oldest first

    attr_reader :editions, :champions

    private

    def execute
      tournaments = Tournament.kept.includes(winner_team: :successor_team).order(year: :desc).to_a
      @editions = tournaments.map { edition(it) }
      @champions = champions_of(tournaments)
    end

    def edition(tournament)
      top = top_scorers.fetch(tournament.id, [])
      Edition.new(tournament:, goals: goals.fetch(tournament.id, 0), watchable: watchable.fetch(tournament.id, 0),
                  top_goals: top.first&.last.to_i, top_scorers: top.map(&:first))
    end

    def goals = @goals ||= per_tournament(Goal.kept)

    def watchable = @watchable ||= per_tournament(Goal.kept.with_watchable_video)

    def per_tournament(goals)
      goals.joins(:match).merge(Match.kept).group("matches.tournament_id").count
    end

    # { tournament_id => [[player, goals], ...] }: everyone level on the most goals, by name.
    # Own goals do not count.
    def top_scorers
      @top_scorers ||= begin
        tops = leaders_by_tournament
        players = Player.where(id: tops.values.flatten(1).map(&:first)).index_by(&:id)
        tops.transform_values { |rows| rows.map { |id, count| [players[id], count] }.sort_by { it.first.name } }
      end
    end

    def leaders_by_tournament
      counts = Goal.kept.excluding_own_goals.joins(:match).merge(Match.kept)
                   .group("matches.tournament_id", :player_id).count
      counts.group_by { |(tournament_id, _), _| tournament_id }.transform_values do |rows|
        best = rows.map(&:last).max
        rows.select { |_, count| count == best }.map { |(_, player_id), count| [player_id, count] }
      end
    end

    # Most titles first; a tie goes to the nation whose last title is the most recent.
    def champions_of(tournaments)
      won = tournaments.select(&:winner_team).group_by { it.winner_team.successor_team || it.winner_team }
      won.map { |team, titles| Champion.new(team:, titles: titles.sort_by(&:year)) }
         .sort_by { [-it.titles.size, -it.titles.last.year] }
    end
  end
end
