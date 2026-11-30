module Teams
  # The opponents a team met most often at the World Cup, twice at least, a nation's earlier names
  # counted with it on both sides: the meetings in order, who won them, and the earlier names an
  # opponent was met under. A shootout counts for the side that won it.
  class FindRivalsService < ApplicationService
    SHOWN = 5

    Rival = Data.define(:team, :matches, :won, :drawn, :lost, :names)

    attr_accessor :team
    attr_reader :rivals

    validates :team, presence: true

    private

    def execute
      family = team.family_ids
      played = Match.kept.where.not(result_type: :scheduled)
                    .where("matches.home_team_id IN (:ids) OR matches.away_team_id IN (:ids)", ids: family)
                    .includes(:tournament, home_team: :successor_team, away_team: :successor_team).order(:date, :id).to_a
      @rivals = played.group_by { opponent(it, family).then { it.successor_team || it } }
                      .map { |rival, matches| rival_of(rival, matches, family) }
                      .select { it.matches.many? }.sort_by { [-it.matches.size, it.team.name] }.first(SHOWN)
    end

    def opponent(match, family) = family.include?(match.home_team_id) ? match.away_team : match.home_team

    def rival_of(rival, matches, family)
      won = matches.count { family.include?(it.winner_team_id) }
      drawn = matches.count { it.winner_team_id.nil? }
      names = matches.map { opponent(it, family) }.reject { it == rival }.uniq.map(&:name)
      Rival.new(team: rival, matches:, won:, drawn:, lost: matches.size - won - drawn, names:)
    end
  end
end
