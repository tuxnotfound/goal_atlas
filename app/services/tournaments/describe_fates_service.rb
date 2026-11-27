module Tournaments
  # How far each team went, in words, for the road's follow line ("second in Group F, then lost
  # in the semi-finals and won the third-place match"), and which stages each team played, for
  # the dots on the stage buttons.
  class DescribeFatesService < ApplicationService
    ORDINALS = %w[won second third fourth fifth].freeze
    EXITS = { "round_of_32" => "went out in the round of 32", "round_of_16" => "went out in the round of 16",
              "quarter_final" => "went out in the quarter-finals", "semi_final" => "lost in the semi-finals" }.freeze
    KNOCKOUT_ORDER = %w[round_of_32 round_of_16 quarter_final semi_final third_place_playoff final].freeze

    attr_accessor :groups, :knockouts # RankGroupsService#stages, and every knockout Match
    attr_reader :fates, :played # { team_id => String }, { stage key => [team_id] }

    private

    def execute
      @played = played_by_stage
      @fates = teams.index_with { fate(it) }.compact_blank
    end

    def teams = (groups.values.flatten.flat_map { it.rows.map { |row| row[:team].id } } + knockouts.flat_map { sides(it) }).uniq

    def sides(match) = [match.home_team_id, match.away_team_id].compact

    # The match for third place is shown with the final, so it counts for the final's stage.
    def played_by_stage
      by_stage = groups.transform_values { |list| list.flat_map { it.rows.map { |row| row[:team].id } } }
      knockouts.each do |match|
        key = match.third_place_playoff? ? "final" : match.stage
        (by_stage[key] ||= []).concat(sides(match))
      end
      by_stage.transform_values(&:uniq)
    end

    def fate(team_id)
      parts = groups.filter_map { |key, list| group_phrase(key, list, team_id) }
      knockout = knockout_phrase(team_id)
      return [*parts, knockout].join(", then ") if knockout
      return if parts.empty?

      [parts.join(", then "), exit_phrase(team_id)].compact.join(", ")
    end

    # Where a team that played no knockout match went out; nil after 1950's final round, which
    # ended that World Cup.
    def exit_phrase(team_id)
      key, group = groups.flat_map { |k, list| list.map { [k, it] } }
                         .reverse.find { |_, g| g.rows.any? { it[:team].id == team_id } }
      return if group.letter.blank?

      key == "second_group_stage" ? "out in the second round" : "out in the group stage"
    end

    def group_phrase(key, list, team_id)
      list.each do |group|
        position = group.rows.index { it[:team].id == team_id }
        next unless position

        where = group.letter.present? ? "Group #{group.letter}" : "the final round"
        where += " of the second round" if key == "second_group_stage" && group.letter.present?
        return "#{ORDINALS[position]} #{'in ' unless position.zero?}#{where}"
      end
      nil
    end

    def knockout_phrase(team_id)
      own = knockouts.select { sides(it).include?(team_id) }.sort_by { KNOCKOUT_ORDER.index(it.stage) }
      last = own.last
      return unless last
      return "#{won?(last, team_id) ? 'won' : 'lost'} the final" if last.final?
      return EXITS[last.stage] unless last.third_place_playoff?

      third = "#{won?(last, team_id) ? 'won' : 'lost'} the third-place match"
      own.any?(&:semi_final?) ? "lost in the semi-finals and #{third}" : third
    end

    def won?(match, team_id) = match.winner_team_id == team_id
  end
end
