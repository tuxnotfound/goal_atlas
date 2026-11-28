module Records
  # The records page. The all-time boards (AllTimeRecords) cut the way the page shows them: a
  # podium of the top three numbers, then everyone down to the tenth place and whoever is level
  # with it; a record many players share as its numbers with everyone on each, until a number is
  # shared by a crowd, which is counted instead. Also the matches behind each hat-trick, and the
  # records a single match, player or World Cup holds (FindSinglesService).
  class BuildPageService < ApplicationService
    DEPTH = 80 # deep enough to see who is level with the tenth place
    SHOWN = 10
    CROWD = 14

    Podium = Data.define(:steps, :rest) # steps: [Tier], the most first; rest: [AllTimeRecords::Entry]
    Tier = Data.define(:count, :holders)
    Shared = Data.define(:board, :tiers, :crowd) # crowd: the Tier counted, not listed, or nil
    HatTrick = Data.define(:goals, :opponent, :year)

    attr_reader :scorers, :scorers_board, :titles, :titles_board, :shared, :nation_lists, :hat_tricks, :singles

    def top_goals = scorers.steps.first&.count
    def top_titles = titles.steps.first&.count

    private

    def execute
      records = AllTimeRecords.new(limit: DEPTH)
      players = records.player_boards.index_by(&:key)
      nations = records.team_boards.index_by(&:key)
      @scorers_board, @titles_board = players.fetch(:goals), nations.fetch(:titles)
      @scorers = podium(scorers_board)
      @titles = podium(titles_board)
      @shared = %i[hat_tricks participations titles].map { shared_record(players.fetch(it)) }
      @nation_lists = %i[matches wins goals presences].map { [nations.fetch(it), leading(nations.fetch(it).entries)] }
      @hat_tricks = hat_trick_matches
      @singles = FindSinglesService.new.tap(&:call).singles
      preload_faces
    end

    def podium(board)
      steps = tiers(board.entries).first(3)
      shown = steps.sum { it.holders.size }
      Podium.new(steps:, rest: leading(board.entries).drop(shown))
    end

    # The entries down to the tenth, and whoever is level with the tenth.
    def leading(entries)
      return entries if entries.size <= SHOWN

      entries.take_while.with_index { |entry, index| index < SHOWN || entry.count == entries[SHOWN - 1].count }
    end

    def tiers(entries)
      entries.chunk_while { |a, b| a.count == b.count }.map { Tier.new(count: it.first.count, holders: it.map(&:entity)) }
    end

    def shared_record(board)
      listed = []
      tiers(board.entries).each do |tier|
        return Shared.new(board:, tiers: listed, crowd: tier) if tier.holders.size > CROWD || listed.sum { it.holders.size } >= SHOWN

        listed << tier
      end
      Shared.new(board:, tiers: listed, crowd: nil)
    end

    # { player_id => [HatTrick] }, oldest first: the matches a player scored three or more in.
    def hat_trick_matches
      counts = Goal.kept.excluding_own_goals.joins(:match).merge(Match.kept).group(:player_id, :match_id).having("COUNT(*) >= 3").count
      matches = Match.where(id: counts.keys.map(&:last)).includes(:home_team, :away_team, :tournament).index_by(&:id)
      scorers = Goal.kept.where(match_id: matches.keys, player_id: counts.keys.map(&:first)).distinct.pluck(:player_id, :match_id, :scoring_team_id)
                    .to_h { |player_id, match_id, team_id| [[player_id, match_id], team_id] }
      counts.map { |(player_id, match_id), goals| [player_id, hat_trick(matches[match_id], scorers[[player_id, match_id]], goals)] }
            .group_by(&:first).transform_values { |rows| rows.map(&:last).sort_by(&:year) }
    end

    def hat_trick(match, team_id, goals)
      opponent = match.home_team_id == team_id ? match.away_team : match.home_team
      HatTrick.new(goals:, opponent: opponent.name, year: match.tournament.year)
    end

    def preload_faces
      people = (scorers.steps.flat_map(&:holders) + scorers.rest.map(&:entity) + shared.flat_map { it.tiers.flat_map(&:holders) }).uniq
      ActiveRecord::Associations::Preloader.new(records: people, associations: :selected_portrait).call
    end
  end
end
