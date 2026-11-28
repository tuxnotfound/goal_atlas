module Matches
  # The page of one match: its goals in the order they came, the shootout, the matches either side
  # of it at its World Cup, each side's road to it there, and every World Cup meeting of the two
  # nations, the teams they played as before included.
  class BuildPageService < ApplicationService
    Leg = Data.define(:match, :opponent, :scored, :conceded, :result) # result: "W", "D" or "L"
    Road = Data.define(:team, :legs)

    attr_accessor :match
    attr_reader :goals, :kicks, :previous_match, :next_match, :roads, :meetings, :videos, :cup_size

    validates :match, presence: true

    def played? = !match.scheduled?

    private

    def execute
      @goals = match.goals_in_order.includes(:goal_tags, :video_links, player: [:selected_portrait, :nationality_team]).to_a
      @kicks = match.shootout_kicks.kept.includes(player: :selected_portrait).ordered.to_a
      @videos = match.video_links.kept.active.to_a
      @previous_match, @next_match = neighbours
      @cup_size = at_this_cup.size
      @roads = both_sides? ? [match.home_team, match.away_team].map { road(it) } : []
      @meetings = both_sides? ? meetings_of(match.home_team, match.away_team) : []
    end

    def both_sides? = match.home_team.present? && match.away_team.present?

    def played = Match.kept.where.not(result_type: :scheduled)

    def at_this_cup = @at_this_cup ||= played.where(tournament_id: match.tournament_id).includes(:home_team, :away_team).order(:date, :id).to_a

    def neighbours
      list = at_this_cup
      index = list.index(match)
      return [list.last, nil] if index.nil? && match.scheduled?
      return [nil, nil] unless index

      [(list[index - 1] if index.positive?), list[index + 1]]
    end

    # The team's matches at this World Cup before this one, the oldest first.
    def road(team)
      family = (team.successor_team || team).family_ids
      legs = at_this_cup.select { |earlier| earlier.date < match.date || (earlier.date == match.date && earlier.id < match.id) }
                        .select { |earlier| [earlier.home_team_id, earlier.away_team_id].intersect?(family) }
      Road.new(team:, legs: legs.map { leg(it, family) })
    end

    def leg(game, family)
      home = family.include?(game.home_team_id)
      scored, conceded = home ? game.final_score : game.final_score.reverse
      Leg.new(match: game, opponent: home ? game.away_team : game.home_team, scored:, conceded:, result: result_for(game, family))
    end

    def result_for(game, family)
      return "D" if game.winner_team_id.nil?

      family.include?(game.winner_team_id) ? "W" : "L"
    end

    def meetings_of(home, away)
      ours = (home.successor_team || home).family_ids
      theirs = (away.successor_team || away).family_ids
      played.where("(home_team_id IN (:ours) AND away_team_id IN (:theirs)) OR (home_team_id IN (:theirs) AND away_team_id IN (:ours))", ours:, theirs:)
            .includes(:home_team, :away_team, :tournament).order(:date, :id).to_a
    end
  end
end
