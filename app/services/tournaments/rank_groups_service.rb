module Tournaments
  # The group tables of a World Cup, for each group stage it had: the first round and, from 1950
  # to 1982, a second one. Each row says whether the team played on afterwards, which covers
  # every format without coding its rules: the winner only (1930, 1950), the top two, the best
  # third-placed teams (1986 to 1994, 2026) and the second-round winners of 1982.
  class RankGroupsService < ApplicationService
    Group = Data.define(:letter, :rows, :matches)
    LATER = {
      "group_stage" => %w[second_group_stage round_of_32 round_of_16 quarter_final semi_final third_place_playoff final],
      "second_group_stage" => %w[round_of_32 round_of_16 quarter_final semi_final third_place_playoff final]
    }.freeze

    attr_accessor :matches_by_stage # { "group_stage" => [Match], ... }
    attr_reader :stages # { "group_stage" => [Group] }, only the group stages that were played

    private

    def execute
      @stages = LATER.keys.select { matches_by_stage[it].present? }.index_with { groups(it) }
    end

    def groups(key)
      later = LATER[key].flat_map { matches_by_stage.fetch(it, []) }.flat_map { [it.home_team_id, it.away_team_id] }.to_set
      matches = matches_by_stage[key].group_by { it.group_letter.to_s }
      GroupStandings.call(matches_by_stage[key]).map do |letter, rows|
        Group.new(letter:, rows: rows.each_with_index.map { |row, index| row.merge(advanced: advanced?(later, row, index)) },
                  matches: matches.fetch(letter, []))
      end
    end

    # 1950's final round ended the World Cup, so its winner, the champion, is the one marked.
    def advanced?(later, row, index)
      later.empty? ? index.zero? : later.include?(row[:team].id)
    end
  end
end
