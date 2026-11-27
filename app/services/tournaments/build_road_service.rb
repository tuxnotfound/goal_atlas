module Tournaments
  # The road from the groups to the final: the stages to pick from, and the group cards and
  # knockout tiles that fill one arena whichever stage is picked, so later rounds zoom in.
  class BuildRoadService < ApplicationService
    Stage = Data.define(:key, :label, :count)
    Card = Data.define(:stage, :group, :rect, :zoom, :split)
    LABELS = { "round_of_32" => "Round of 32", "round_of_16" => "Round of 16", "quarter_final" => "Quarter-finals",
               "semi_final" => "Semi-finals", "final" => "Final" }.freeze
    GRIDS = { 1 => [1, 1], 2 => [2, 1], 3 => [3, 1], 4 => [2, 2], 6 => [3, 2], 8 => [4, 2], 12 => [4, 3] }.freeze
    CARD = [297.0, 290.0].freeze # a group card's size at zoom 1
    WIDTH = 1188.0 # the arena's width in pixels at a desktop window
    SPLIT_WIDTH = 560 # wide enough to show a group's table and results side by side

    attr_accessor :groups, :bracket, :knockouts # RankGroupsService#stages, the bracket, every knockout Match
    attr_reader :stages, :cards, :tiles, :height, :fates, :played

    private

    def execute
      @height = tall? ? 1080 : 580
      @tiles = run(LayOutKnockoutsService.new(bracket:, height:)).tiles
      @stages = group_stages + knockout_stages
      @cards = groups.flat_map { |key, list| cards_for(key, list) }
      described = run(DescribeFatesService.new(groups:, knockouts:))
      @fates = described.fates
      @played = described.played
    end

    def run(service)
      service.call
      absorb_errors(service)
      service
    end

    # 2026: twelve groups and a round of 32 need more room than eight groups do.
    def tall? = groups.values.any? { it.size > 8 } || bracket&.dig(:rounds)&.include?(:round_of_32)

    def group_stages
      groups.map do |key, list|
        label =
          if key == "group_stage" then "Groups"
          elsif list.one? && list.first.letter.blank? then "Final round"
          else "Second round"
          end
        Stage.new(key:, label:, count: list.sum { it.matches.size })
      end
    end

    def knockout_stages
      tiles.reject(&:third).map(&:stage).uniq.reverse.map do |key|
        Stage.new(key:, label: LABELS[key], count: tiles.count { it.stage == key && !it.third })
      end
    end

    def cards_for(key, list)
      cols, rows = GRIDS.fetch(list.size) { [4, (list.size / 4.0).ceil] }
      width, height_share = 1.0 / cols, 1.0 / rows
      list.each_with_index.map do |group, index|
        rect = [(index % cols) * width, (index / cols) * height_share, width, height_share]
        split = width * WIDTH >= SPLIT_WIDTH
        Card.new(stage: key, group:, rect:, zoom: card_zoom(split ? width / 2 : width, height_share), split:)
      end
    end

    # A wide card shows its table and results side by side, so each half sizes it like a card.
    def card_zoom(width, height_share)
      [width * WIDTH / CARD[0], height_share * height / CARD[1]].min.clamp(1.0, 1.5).round(2)
    end
  end
end
