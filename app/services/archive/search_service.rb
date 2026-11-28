module Archive
  # The search page: the teams, players, World Cups, matches and stadiums that answer what was
  # typed (Fitting says how well a name answers). When nothing of a kind holds the words, a slip of
  # the keys still finds a name close enough, by PostgreSQL trigram similarity. Matches are those
  # of the nations found, their meetings first when the search names two. The best fit of all
  # leads the page, a team before a player before a World Cup before a stadium. SearchFactsService
  # adds the numbers shown beside them.
  class SearchService < ApplicationService
    include Fitting

    SHORTEST = 2
    SHOWN = { "teams" => 6, "players" => 12, "cups" => 6, "matches" => 8, "grounds" => 6 }.freeze
    Top = Data.define(:kind, :record)

    attr_accessor :q, :only
    attr_reader :teams, :players, :cups, :grounds, :matches, :counts, :meetings, :top, :facts

    def query = fold(q.to_s.strip)
    def ready? = query.length >= SHORTEST
    def kind = (only.to_s if SHOWN.key?(only.to_s))
    def total = counts.values.sum
    def found? = ready? && total.positive?

    private

    def execute
      @teams = @players = @cups = @grounds = @matches = []
      @counts = SHOWN.transform_values { 0 }
      @meetings = 0
      search if ready?
      @top = best if found? && kind.nil?
      @facts = SearchFactsService.new(teams:, players:, cups:, grounds:, top:).tap(&:call)
    end

    def search
      @teams = ranked(Team.kept.to_a, ->(team) { team_fit(team, query) }) { |team, score| [-score, team.name] }
      player_ids = ranked(Player.kept.pluck(:id, :name), ->((_, name)) { player_fit(name, query) }) { |(id, name), score| [-score, -goals[id].to_i, name] }
      player_ids = Player.kept.where("name % ?", q.to_s.strip).pluck(:id, :name) if player_ids.empty? && query.length > 3
      @players = Player.where(id: player_ids.first(SHOWN["players"]).map(&:first)).includes(:nationality_team, :selected_portrait)
                       .index_by(&:id).values_at(*player_ids.first(SHOWN["players"]).map(&:first))
      @cups = ranked(Tournament.kept.to_a, ->(cup) { cup_fit(cup, query) }) { |cup, score| [-score, -cup.year] }
      @grounds = ranked(Stadium.kept.to_a, ->(ground) { ground_fit(ground, query) }) { |ground, score| [-score, -held[ground.id].to_i, ground.name] }
      @teams = Team.kept.where("name % ?", q.to_s.strip).to_a if teams.empty? && query.length > 3
      @counts = { "teams" => teams.size, "players" => player_ids.size, "cups" => cups.size, "matches" => 0, "grounds" => grounds.size }
      find_matches
    end

    # What answers, best first.
    def ranked(items, score, &order)
      items.map { [it, score.call(it)] }.select { |_, value| value.positive? }.sort_by(&order).map(&:first)
    end

    def goals = @goals ||= Goal.kept.excluding_own_goals.group(:player_id).count
    def held = @held ||= played.group(:stadium_id).count
    def played = Match.kept.where.not(result_type: :scheduled)

    def find_matches
      families = teams.map { it.successor_team || it }.uniq.map(&:family_ids)
      return if families.empty?

      list = played.where("home_team_id IN (:ids) OR away_team_id IN (:ids)", ids: families.flatten)
      meeting = meeting_sql(families)
      @counts["matches"] = list.count
      @meetings = meeting ? list.where(meeting).count : 0
      ordered = meeting ? list.order(Arel.sql("CASE WHEN #{meeting} THEN 0 ELSE 1 END")) : list
      @matches = ordered.order(date: :desc, id: :desc).limit(SHOWN["matches"])
                        .includes(:home_team, :away_team, :stadium, :tournament, goals_in_order: [:player, :video_links]).to_a
    end

    # A match between two of the nations found, or nil when the search found one nation.
    def meeting_sql(families)
      return if families.size < 2

      pairs = families.combination(2).map do |ours, theirs|
        Match.sanitize_sql_array(["(home_team_id IN (:ours) AND away_team_id IN (:theirs)) OR " \
                                  "(home_team_id IN (:theirs) AND away_team_id IN (:ours))", { ours:, theirs: }])
      end
      "(#{pairs.join(' OR ')})"
    end

    def best
      candidates = [["teams", teams.first, -> { team_fit(teams.first, query) }], ["players", players.first, -> { player_fit(players.first.name, query) }],
                    ["cups", cups.first, -> { cup_fit(cups.first, query) }], ["grounds", grounds.first, -> { ground_fit(grounds.first, query) }]]
      present = candidates.select { it[1] }
      return if present.empty?

      kind, record, = present.each_with_index.max_by { |(_, _, score), order| [score.call, -order] }.first
      Top.new(kind:, record:)
    end
  end
end
