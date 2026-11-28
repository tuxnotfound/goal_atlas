module Players
  # The page of one player: every World Cup he was at, with his team's finish, his goals, his
  # shootout kicks and his awards there; the World Cup picked on the page; where his goals put him
  # among every scorer, or among his nation's; and the goals worth starting with, picked by rule.
  class BuildPageService < ApplicationService
    PODIUM = 3 # steps
    CROWD = 4  # more level than this on one total, and that total stays off the podium

    # One World Cup he was at. record: his PlayerTournamentRecord; finish: his team's
    # TeamTournamentRecord there, or nil.
    Cup = Data.define(:record, :finish, :goals, :kicks) do
      def year = record.tournament.year
      def champion? = finish&.champion? || false
    end
    Board = Data.define(:steps, :rank, :all_time) # steps: [Tier], the most first
    Tier = Data.define(:count, :holders)
    # kind: "first", "final", "many", "best" or "latest"; goals: the goals it stands for; cup: for "best".
    Highlight = Data.define(:kind, :goals, :cup)

    attr_accessor :player, :cup
    attr_reader :team, :cups, :goals, :kicks, :all_time, :for_team, :board

    validates :player, presence: true

    def picked = @picked ||= cups.find { it.year == cup.to_i } || titles.last || cups.max_by { [it.goals.size, it.year] }
    def titles = cups.select(&:champion?)
    def awards = cups.flat_map { it.record.awards }

    def highlights
      by_match = goals.chunk_while { |one, two| one.match_id == two.match_id }.to_a
      scoring = cups.select { it.goals.any? }
      list = goals.any? ? [Highlight.new(kind: "first", goals: [goals.first], cup: nil)] : []
      by_match.select { it.first.match.final? }.last(2).each { list << Highlight.new(kind: "final", goals: it, cup: nil) }
      by_match.select { it.size >= 3 && !it.first.match.final? }.last(1).each { list << Highlight.new(kind: "many", goals: it, cup: nil) }
      list << Highlight.new(kind: "best", goals: [], cup: scoring.max_by { [it.goals.size, it.year] }) if scoring.size >= 2
      list << Highlight.new(kind: "latest", goals: [goals.last], cup: nil) if goals.size >= 3 && list.none? { it.goals.include?(goals.last) }
      list
    end

    private

    def execute
      @team = player.nationality_team
      @goals = Goal.kept.excluding_own_goals.where(player:).joins(:match).merge(Match.kept)
                   .includes(:goal_tags, :video_links, match: %i[home_team away_team tournament]).order(Goals::BuildPageService::ORDER).to_a
      @kicks = player.shootout_kicks.kept.includes(match: %i[home_team away_team tournament]).to_a
      finishes = finishes_of(team)
      @cups = PlayerTournamentRecord.for_player(player).map do |record|
        id = record.tournament.id
        Cup.new(record:, finish: finishes[id], goals: goals.select { it.match.tournament_id == id }, kicks: kicks.select { it.match.tournament_id == id })
      end
      rank_him
    end

    # His team's record at each World Cup, under the name he played for when the nation had two.
    def finishes_of(team)
      return {} unless team

      TeamTournamentRecord.for_team(team.successor_team || team).group_by { it.tournament.id }
                          .transform_values { |records| records.find { it.team == team } || records.first }
    end

    # Where his goals put him among every scorer and among his nation's. The page shows the all-time
    # podium if he stands on it, or else his nation's.
    def rank_him
      scorers = Goal.kept.excluding_own_goals.joins(:match).merge(Match.kept)
      @all_time = board_of(scorers, true)
      @for_team = (board_of(scorers.where(scoring_team_id: (team.successor_team || team).family_ids), false) if team)
      @board = [all_time, for_team].compact.find { on?(it) }
    end

    def on?(board) = board.steps.any? { it.holders.include?(player) }

    def board_of(scope, all_time)
      counts = scope.group(:player_id).count
      mine = counts[player.id]
      totals = counts.values.uniq.sort.reverse.first(PODIUM)
      people = Player.where(id: counts.select { |_, total| totals.include?(total) }.keys).includes(:selected_portrait, :nationality_team).order(:name).to_a
      steps = totals.map { |total| Tier.new(count: total, holders: people.select { counts[it.id] == total }) }.take_while { it.holders.size <= CROWD }
      Board.new(steps:, rank: mine && (1 + counts.count { |_, total| total > mine }), all_time:)
    end
  end
end
