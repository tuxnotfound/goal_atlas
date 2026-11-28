module Teams
  # The page of one nation, its earlier names included: every World Cup it played and how far it
  # went, the World Cup picked on the page with its matches, top scorers and awards, its scorers
  # and awards over all World Cups, its old rivals, and its goals or its matches as a list.
  class BuildPageService < ApplicationService
    # The ladder's rungs, lowest first. The last 32 shows only for a team whose World Cup ended there.
    RUNGS = %w[group last32 last16 last8 semis final champions].freeze
    DEPTH = { final: "final", third_place_playoff: "semis", semi_final: "semis", quarter_final: "last8",
              round_of_16: "last16", round_of_32: "last32", group_stage: "group" }.freeze

    # record: the TeamTournamentRecord of the name the nation went furthest under; also: the records
    # of any other name it played the same World Cup under (East Germany in 1974).
    Cup = Data.define(:record, :rung, :also)

    attr_accessor :team, :cup, :list, :list_cup, :limit
    attr_reader :cups, :tournaments, :people, :rivals, :listing, :picked_matches, :picked_top, :picked_awards

    validates :team, presence: true

    def picked = @picked ||= cups.find { it.record.tournament.year == cup.to_i } || titles.last || cups.last
    def rungs = cups.any? { it.rung == "last32" } ? RUNGS : RUNGS - ["last32"]
    def titles = cups.select { it.rung == "champions" }
    def finals_lost = cups.select { it.rung == "final" }
    def matches_list? = list.to_s == "matches"
    def played_years = cups.map { it.record.tournament.year }

    # Every match the nation played under any of its names, each once.
    def all_matches = @all_matches ||= cups.flat_map { [it.record, *it.also] }.flat_map(&:matches).uniq
    def wins = all_matches.count { team.family_ids.include?(it.winner_team_id) }

    private

    def execute
      @cups = TeamTournamentRecord.for_team(team).chunk_while { |one, two| one.tournament == two.tournament }
                                  .map { |records| Cup.new(record: records.first, rung: rung(records.first), also: records.drop(1)) }
      @tournaments = Tournament.kept.where(id: played.select(:tournament_id)).order(:year).to_a
      @people = FindPeopleService.new(team:).tap(&:call)
      @rivals = FindRivalsService.new(team:).tap(&:call).rivals
      describe_picked if picked
      @listing = (matches_list? ? Matches::ListService : Goals::ListService).new(team: team.slug, cup: list_cup, limit:).tap(&:call)
    end

    def played = Match.kept.where.not(result_type: :scheduled)

    def rung(record)
      return "champions" if record.champion?
      return "final" if record.runner_up?
      return second_round(record.tournament) if record.deepest_stage == :second_group_stage

      DEPTH.fetch(record.deepest_stage, "group")
    end

    # A second group stage stands where its number of teams puts it: eight in 1974 and 1978, twelve in 1982.
    def second_round(tournament)
      @second_rounds ||= played.second_group_stage.pluck(:tournament_id, :home_team_id, :away_team_id)
                               .group_by(&:first).transform_values { it.flat_map { |row| row.drop(1) }.uniq.size }
      teams = @second_rounds.fetch(tournament.id, 8)
      return "semis" if teams <= 4

      teams <= 8 ? "last8" : "last16"
    end

    # The World Cup picked, under the name the nation played it: its matches in order, the top
    # scorers there, the players' awards.
    def describe_picked
      tournament = picked.record.tournament
      family = [picked.record.team.id]
      @picked_matches = Match.where(id: picked.record.matches.map(&:id)).includes(:home_team, :away_team).order(:date, :id).to_a
      counts = Goal.kept.excluding_own_goals.joins(:match).where(matches: { tournament_id: tournament.id }, scoring_team_id: family)
                   .group(:player_id).count
      best = counts.values.max
      @picked_top = best ? [Player.where(id: counts.select { |_, goals| goals == best }.keys).includes(:selected_portrait).order(:name).to_a, best] : nil
      @picked_awards = TournamentAward.where(tournament:).joins(:player).where(players: { nationality_team_id: family }).includes(:player)
                                      .sort_by { FindPeopleService::CABINET.index(it.award_type) || FindPeopleService::CABINET.size }
    end
  end
end
