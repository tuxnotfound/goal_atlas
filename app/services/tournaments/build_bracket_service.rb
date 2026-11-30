module Tournaments
  # Orders a World Cup's knockout matches into a tree: each round's matches are arranged so that
  # round[2i] and round[2i + 1] both feed round above[i]. Rounds are added backwards from the
  # final only while their match count is canonical (SF 2, QF 4, R16 8), so a round that cannot
  # be slotted stops the climb. 1974 and 1978 had no semi-finals: their final was fed by two
  # second-round groups. 1950 had no final, so it has no bracket.
  class BuildBracketService < ApplicationService
    ROUNDS = %i[semi_final quarter_final round_of_16 round_of_32].freeze
    PARENT = { semi_final: :final, quarter_final: :semi_final, round_of_16: :quarter_final,
               round_of_32: :round_of_16 }.freeze
    EXPECTED = { semi_final: 2, quarter_final: 4, round_of_16: 8, round_of_32: 16 }.freeze

    attr_accessor :matches_by_stage # { "final" => [Match], "semi_final" => [...], ... }
    attr_reader :bracket # nil when there was no final

    private

    def execute
      return if final.nil?

      @bracket =
        if structured? then structured_bracket
        elsif semis.size == 2 then traced_bracket
        else second_round_bracket
        end
    end

    def stage(key) = matches_by_stage.fetch(key.to_s, [])

    def final = stage(:final).first

    def semis = @semis ||= dedupe(stage(:semi_final))

    # The 2026 bracket was seeded with source labels ("W74", "1E") before any winner was known,
    # so it is ordered from the fixed match-number feeder map instead of by tracing winners.
    def structured?
      Match::KNOCKOUT_STAGES.any? { |key| stage(key).any? { it.home_source_label.present? } }
    end

    def structured_bracket
      levels = { final: [final] }
      ROUNDS.each { |round| levels[round] = levels[PARENT[round]].flat_map { feeders(it) } }
      rounds = [:final]
      ROUNDS.each do |round|
        break unless stage(round).any? && levels[round].compact.size == EXPECTED[round]

        rounds.unshift(round)
      end
      tree(**levels.except(:final), rounds:)
    end

    # The two matches that feed a match's sides, parsed from its "W##" source labels: nil for a
    # side fed by a group position or not linked yet.
    def feeders(match)
      [match&.home_source_label, match&.away_source_label].map do |label|
        label =~ /\AW(\d+)\z/ ? by_number[Regexp.last_match(1).to_i] : nil
      end
    end

    def by_number
      @by_number ||= Match::KNOCKOUT_STAGES.flat_map { stage(it) }.index_by(&:match_number)
    end

    def traced_bracket
      ordered_semis = children_in_order(final, semis)
      quarters = dedupe(stage(:quarter_final))
      return tree(semi_final: ordered_semis, rounds: %i[semi_final final]) unless quarters.size == 4

      ordered_quarters = ordered_semis.flat_map { children_in_order(it, quarters) }
      r16 = fit_under(ordered_quarters, dedupe(stage(:round_of_16)))
      rounds = %i[quarter_final semi_final final]
      rounds.unshift(:round_of_16) if r16
      tree(semi_final: ordered_semis, quarter_final: ordered_quarters, round_of_16: r16 || [], rounds:)
    end

    # Fits the round of 16 under the four ordered quarter-finals, with a bye where a team walked
    # over (1938: Sweden, after Austria withdrew). nil when the matches cannot all be slotted.
    def fit_under(quarters, matches)
      return if matches.empty?

      remaining = matches.dup
      slots = quarters.flat_map do |qf|
        [qf.home_team, qf.away_team].map do |team|
          remaining.delete(remaining.find { it.winner_team_id == team.id }) || { bye: true, team: }
        end
      end
      slots if remaining.empty?
    end

    # 1974 and 1978: two second-round groups, whose winners played the final.
    def second_round_bracket
      outcomes = second_round_winners
      tree(group_outcomes: outcomes, rounds: %i[group_outcome final]) if outcomes
    end

    def second_round_winners
      standings = GroupStandings.call(stage(:second_group_stage))
      return unless standings.size == 2

      outcomes = [final.home_team_id, final.away_team_id].map do |id|
        letter, rows = standings.find { |_, group| group.first[:team].id == id }
        letter && { team: rows.first[:team], group_letter: letter }
      end
      outcomes if outcomes.all?
    end

    def tree(rounds:, semi_final: [], quarter_final: [], round_of_16: [], round_of_32: [], group_outcomes: [])
      { final:, third_place: stage(:third_place_playoff).first, semis: semi_final, quarters: quarter_final,
        round_of_16:, round_of_32:, group_outcomes:, rounds: }
    end

    # Folds replays into one slot: matches between the same two teams collapse to the latest,
    # the one that decided who went through (1934 and 1938).
    def dedupe(matches)
      matches.sort_by(&:date).index_by { [it.home_team_id, it.away_team_id].sort }.values
    end

    # [the child whose winner is the parent's home side, the one whose winner is its away side],
    # slotting a leftover child where a winner cannot be traced, so a data gap does not crash.
    def children_in_order(parent, pool)
      remaining = pool.dup
      home = remaining.delete(remaining.find { it.winner_team_id == parent.home_team_id })
      away = remaining.delete(remaining.find { it.winner_team_id == parent.away_team_id })
      [home || remaining.shift, away || remaining.shift]
    end
  end
end
