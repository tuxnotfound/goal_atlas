module Teams
  # A team's people at the World Cup, a nation's earlier names counted with it: everyone who scored
  # for it, the most goals first, with the World Cups they scored at; the podium of the leading
  # totals; and every award its players won.
  class FindPeopleService < ApplicationService
    PODIUM = 3 # steps
    CROWD = 4  # more level than this on one total, and that total stays off the podium
    WALL = 22  # faces in the banner
    CABINET = %w[golden_ball silver_ball bronze_ball golden_glove best_young_player golden_boot silver_boot bronze_boot].freeze

    Scorer = Data.define(:player, :goals, :years)
    Tier = Data.define(:count, :holders)
    Shelf = Data.define(:award, :winners) # award: "Golden Ball"
    Winner = Data.define(:player, :years)

    attr_accessor :team
    attr_reader :scorers, :podium, :awards, :awards_since, :own_goals

    validates :team, presence: true

    def goals = scorers.sum(&:goals)

    # The scorers after the podium.
    def rest = scorers.drop(podium.sum { it.holders.size })

    # The scorers whose portraits can fill the banner, the most goals first.
    def wall = scorers.select { it.player.selected_portrait&.file_exists? }.first(WALL)

    private

    def execute
      family = team.family_ids
      @scorers = scorers_of(family)
      @podium = steps
      @awards = cabinet(family)
      @awards_since = TournamentAward.joins(:tournament).minimum("tournaments.year")
      @own_goals = Goal.kept.joins(:match).merge(Match.kept).where(scoring_team_id: family, goal_type: :own_goal).count
    end

    def scorers_of(family)
      counts = Goal.kept.excluding_own_goals.where(scoring_team_id: family).joins(match: :tournament).merge(Match.kept)
                   .group(:player_id, "tournaments.year").count
      players = Player.where(id: counts.keys.map(&:first)).includes(:selected_portrait).index_by(&:id)
      counts.group_by { |(id, _), _| id }.map do |id, rows|
        Scorer.new(player: players[id], goals: rows.sum(&:last), years: rows.map { |(_, year), _| year }.sort)
      end.sort_by { [-it.goals, it.player.name] }
    end

    # The leading totals, a step each, everyone level on a total sharing its step.
    def steps
      scorers.chunk_while { |one, two| one.goals == two.goals }.first(PODIUM)
             .take_while { it.size <= CROWD }
             .map { Tier.new(count: it.first.goals, holders: it.map(&:player)) }
    end

    # One shelf an award, each winner once with the years.
    def cabinet(family)
      wins = TournamentAward.joins(:player).where(players: { nationality_team_id: family }).includes(:tournament, player: :selected_portrait)
      wins.group_by(&:award_type).sort_by { |type, _| CABINET.index(type) || CABINET.size }.map do |type, list|
        winners = list.group_by(&:player).map { |player, own| Winner.new(player:, years: own.map { it.tournament.year }.sort) }
        Shelf.new(award: type.titleize, winners: winners.sort_by { it.years.first })
      end
    end
  end
end
