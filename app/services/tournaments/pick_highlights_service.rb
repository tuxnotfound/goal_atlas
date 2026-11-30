module Tournaments
  # The cards under "Highlights": the goal that won the final, the hat-tricks (the final's
  # first), the fastest goal, the biggest win and the match with the most goals. They are picked
  # from the archive, so every World Cup gets its own.
  class PickHighlightsService < ApplicationService
    Card = Data.define(:title, :kicker, :detail, :goal, :player, :match)
    HAT_TRICKS = 2
    WORDS = %w[zero one two three four five six seven eight nine ten eleven twelve].freeze
    ROUNDS = { "round_of_32" => "the round of 32", "round_of_16" => "the round of 16", "quarter_final" => "a quarter-final",
               "semi_final" => "a semi-final", "third_place_playoff" => "the match for third place",
               "final" => "the final" }.freeze
    STAGES = { "round_of_32" => "Round of 32", "round_of_16" => "Round of 16", "quarter_final" => "Quarter-final",
               "semi_final" => "Semi-final", "third_place_playoff" => "Third place", "final" => "Final" }.freeze

    attr_accessor :matches, :goals_by_match
    attr_reader :cards

    private

    def execute
      played = matches.reject(&:scheduled?)
      biggest = played.max_by { [margin(it), total(it), -it.date.jd] }
      busiest = played.max_by { [total(it), -it.date.jd] }
      @cards = [final_winner, *hat_tricks, fastest_goal, match_card("The biggest win", biggest),
                (match_card("The most goals in a match", busiest) unless busiest == biggest)].compact
    end

    def goals_of(match) = goals_by_match.fetch(match.id, [])

    def final_winner
      final = matches.find(&:final?)
      return unless final&.winner_team_id && final.home_penalties.nil?

      goal = decisive_goal(final)
      goal_card("The goal that won the final", goal, "#{goal.player.name}, #{minute(goal)}.") if goal
    end

    # The winner's goal after which they led for good.
    def decisive_goal(match)
      home_won = match.winner_team_id == match.home_team_id
      before = [0, 0]
      goals_of(match).select do |goal|
        after = [goal.score_after_goal_home, goal.score_after_goal_away]
        took_lead = leads?(after, home_won) && !leads?(before, home_won)
        before = after
        took_lead
      end.last
    end

    def leads?((home, away), home_won) = home_won ? home > away : away > home

    def hat_tricks
      tricks = matches.flat_map do |match|
        goals_of(match).reject(&:own_goal?).group_by(&:player).filter_map { |player, list| [match, player, list] if list.size >= 3 }
      end
      tricks.sort_by { |match, _, list| [match.final? ? 0 : 1, -list.size, match.date] }.first(HAT_TRICKS).map do |match, player, list|
        title = list.size == 3 ? "A hat-trick" : "#{WORDS[list.size].capitalize} goals"
        goal_card("#{title} in #{round(match)}", list.first, "#{player.name} at #{list.map { minute(it) }.to_sentence(last_word_connector: " and ")}.")
      end
    end

    def fastest_goal
      goal = goals_by_match.values.flatten.min_by { [Goal::PERIODS[it.period.to_sym], it.minute, it.stoppage_time.to_i] }
      goal_card("The fastest goal", goal, "#{goal.player.name} in the #{goal.minute.ordinalize} minute.") if goal
    end

    def goal_card(title, goal, detail)
      match = matches.find { it.id == goal.match_id }
      Card.new(title:, kicker: "#{stage(match)} · #{score_line(match)}", detail:, goal:, player: goal.player, match:)
    end

    def match_card(title, match)
      return unless match && total(match).positive?

      detail = "#{score_line(match)}#{", #{WORDS[total(match)] || total(match)} goals" if title.include?('most')}."
      Card.new(title:, kicker: "#{stage(match)} · #{match.date.strftime('%-d %B')}", detail:, goal: nil, player: nil, match:)
    end

    # 1950's second group stage had one group, the final round; 1974 to 1982 had lettered ones.
    def stage(match)
      return "Group #{match.group_letter}" if match.group_stage? && match.group_letter.present?
      return match.group_letter.present? ? "Second round" : "Final round" if match.second_group_stage?

      STAGES.fetch(match.stage, "Group stage")
    end

    def round(match)
      return "Group #{match.group_letter}" if match.group_stage? && match.group_letter.present?
      return "the group stage" if match.group_stage?
      return match.group_letter.present? ? "the second round" : "the final round" if match.second_group_stage?

      ROUNDS.fetch(match.stage)
    end

    def score_line(match)
      home, away = scores(match)
      "#{match.home_label} #{home}–#{away} #{match.away_label}"
    end

    def scores(match) = [match.home_score_after_extra_time || match.home_score, match.away_score_after_extra_time || match.away_score]

    def total(match) = scores(match).sum

    def margin(match) = scores(match).reduce(:-).abs

    def minute(goal) = goal.stoppage_time ? "#{goal.minute}+#{goal.stoppage_time}′" : "#{goal.minute}′"
  end
end
