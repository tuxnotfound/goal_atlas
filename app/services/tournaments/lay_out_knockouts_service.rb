module Tournaments
  # Places a World Cup's knockout matches in the road's arena. The final fills it; each earlier
  # round splits its parent's space in two, alternating left/right and top/bottom, so a match
  # always sits inside the one it led to. The match for third place sits under the final, as on
  # the bracket it replaces. Each tile is drawn as large as its cell allows without cutting a name.
  class LayOutKnockoutsService < ApplicationService
    # layout: "wide" faces the two teams across the middle (the final, the quarter-finals and
    # the match for third place), "stacked" puts one above the other (the semi-finals), and
    # "compact" shows faces only (earlier rounds). mirror: the right half of the bracket mirrors
    # the left, so the two halves meet in the middle at the final.
    Tile = Data.define(:match, :bye, :stage, :depth, :rect, :zoom, :third, :layout, :mirror)
    LAYOUTS = %w[wide stacked wide compact compact].freeze
    LEVELS = { 1 => :semis, 2 => :quarters, 3 => :round_of_16, 4 => :round_of_32 }.freeze
    STAGES = %w[final semi_final quarter_final round_of_16 round_of_32].freeze
    # By depth: the tile's content height at zoom 1, and the most zoom its width allows. The
    # content counts a line for the tile's note, which every tile of a stage keeps room for.
    FIT = { 0 => [232, 2.6], 1 => [360, 2.0], 2 => [215, 1.3], 3 => [250, 1.0], 4 => [288, 1.0] }.freeze
    THIRD_FIT = [165, 1.3].freeze
    THIRD_RECT = [0.25, 0.7, 0.5, 0.3].freeze
    FINAL_SHARE = 0.7 # of the arena's height, when the match for third place sits below

    attr_accessor :bracket, :height # from BuildBracketService, and the arena's height in pixels
    attr_reader :tiles

    private

    def execute
      @tiles = []
      return unless bracket

      rects = { [0, 0] => [0.0, 0.0, 1.0, 1.0] }
      levels.each_with_index do |entries, depth|
        entries.each_with_index do |entry, index|
          rect = rects[[depth, index]] ||= split(rects[[depth - 1, index / 2]], depth, index)
          @tiles << tile(entry, depth, rect) if entry
        end
      end
      @tiles << third_tile if bracket[:third_place]
    end

    def levels
      depths = bracket[:rounds].count { STAGES.include?(it.to_s) }
      (0...depths).map { |depth| depth.zero? ? [bracket[:final]] : bracket[LEVELS[depth]] }
    end

    def split((x, y, width, height), depth, index)
      if depth.odd? then [x + (index.odd? ? width / 2 : 0), y, width / 2, height]
      else [x, y + (index.odd? ? height / 2 : 0), width, height / 2]
      end
    end

    def tile(entry, depth, rect)
      rect = [0.0, 0.0, 1.0, FINAL_SHARE] if depth.zero? && bracket[:third_place]
      bye = entry.is_a?(Hash) ? entry[:team] : nil
      Tile.new(match: (entry unless bye), bye:, stage: STAGES[depth], depth:, rect:, zoom: zoom(rect, FIT[depth]), third: false,
               layout: LAYOUTS[depth], mirror: depth.positive? && rect.first >= 0.5)
    end

    def third_tile
      Tile.new(match: bracket[:third_place], bye: nil, stage: "final", depth: 0, rect: THIRD_RECT,
               zoom: zoom(THIRD_RECT, THIRD_FIT), third: true, layout: "wide", mirror: false)
    end

    def zoom(rect, (content, cap))
      [cap, rect[3] * height / content].min.round(2)
    end
  end
end
