module Tournaments
  # Everything the page of one World Cup shows: the banner, the road from the groups to the
  # final, the awards and the highlights. It loads the World Cup's matches and goals once and
  # hands them to the services that shape each part.
  class BuildPageService < ApplicationService
    Hero = Data.define(:dek, :teams, :matches, :goals, :scorers)
    ORDINALS = %w[first second third fourth fifth sixth].freeze

    attr_accessor :tournament
    attr_reader :hero, :years, :wall, :scorers, :road, :awards, :highlights, :goals_by_match, :goal_counts

    validates :tournament, presence: true

    private

    def execute
      @wall = EditionWall.for(tournament.year)
      @years = Tournament.kept.order(:year).pluck(:year)
      @goals_by_match = goals.group_by(&:match_id)
      @scorers = goals.reject(&:own_goal?).map(&:player).uniq.index_by(&:slug)
      @hero = Hero.new(dek: [final_sentence, titles_sentence].compact.join(" "), teams: team_count,
                       matches: matches.size, goals: goals.size, scorers: scorers.size)
      @road = build_road
      @goal_counts = count_goals
      @awards = run(RankAwardsService.new(tournament:, goals: goal_counts))
      @highlights = run(PickHighlightsService.new(matches:, goals_by_match:)).cards
    end

    def run(service)
      service.call
      absorb_errors(service)
      service
    end

    def matches
      @matches ||= Match.kept.where(tournament:).includes(:home_team, :away_team, :stadium).ordered_by_date.to_a
    end

    def goals
      @goals ||= Goal.kept.joins(:match).merge(Match.kept).where(matches: { tournament_id: tournament.id })
                     .includes(:player, :scoring_team).ordered_within_match.to_a
    end

    def build_road
      by_stage = matches.group_by(&:stage)
      bracket = run(BuildBracketService.new(matches_by_stage: by_stage)).bracket
      groups = run(RankGroupsService.new(matches_by_stage: by_stage)).stages
      knockouts = matches.select { Match::KNOCKOUT_STAGES.include?(it.stage) }
      run(BuildRoadService.new(groups:, bracket:, knockouts:))
    end

    # { Player => goals }, the most first. Own goals do not count.
    def count_goals
      goals.reject(&:own_goal?).group_by(&:player).transform_values(&:size).sort_by { |player, count| [-count, player.name] }.to_h
    end

    def team_count = matches.flat_map { [it.home_team_id, it.away_team_id] }.compact.uniq.size

    def final_sentence
      final = matches.find(&:final?)
      return final_round_sentence unless final
      return unless final.winner_team_id

      won_home = final.winner_team_id == final.home_team_id
      loser = won_home ? final.away_team : final.home_team
      own, other = [final.home_score_after_extra_time || final.home_score, final.away_score_after_extra_time || final.away_score]
                   .then { won_home ? it : it.reverse }
      return "Drew #{own}–#{other} with #{loser.name} in the final and won #{penalties(final, won_home)} on penalties." if final.home_penalties

      "Beat #{loser.name} #{own}–#{other}#{' after extra time' if final.after_extra_time?} in the final."
    end

    def penalties(final, won_home) = [final.home_penalties, final.away_penalties].then { won_home ? it : it.reverse }.join("–")

    # 1950 had no final: a final round of four decided it.
    def final_round_sentence
      runner_up = tournament.runner_up_team
      "Finished top of the final round, ahead of #{runner_up.name}. There was no final." if tournament.winner_team && runner_up
    end

    # Titles count for the nation today, so West Germany's are Germany's.
    def titles_sentence
      winner = tournament.winner_team
      return unless winner

      nation = winner.successor_team || winner
      years = Tournament.kept.where(winner_team_id: nation.family_ids).where(year: ..tournament.year).order(:year).pluck(:year)
      earlier = years - [tournament.year]
      "Their #{ORDINALS[years.size - 1] || years.size.ordinalize} title#{", after #{earlier.to_sentence(last_word_connector: " and ")}" if earlier.any?}."
    end
  end
end
