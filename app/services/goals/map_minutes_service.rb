module Goals
  # The minute map on the goals list: a bar for every minute of play from 1′ to 120′, and after the
  # 45th, the 90th, the 105th and the 120th a bar for each minute added there, as many as the
  # archive needs; then how many of the goals asked for fall on each bar. A goal's place in play is
  # minute × 100 + added minute, so 45+6′ comes before 46′.
  class MapMinutesService < ApplicationService
    Bin = Data.define(:minute, :stoppage, :index) do
      def key = stoppage ? "#{minute}+#{stoppage}" : minute.to_s
      def label = "#{key}′"
      def place = (minute * 100) + stoppage.to_i
    end
    Segment = Data.define(:bins, :gap) # gap after it: :small, :big or nil

    attr_accessor :goals # the goals to count, before any pick of minutes
    attr_reader :bins, :segments, :counts, :top

    # The bin a key ("81", "90+3") names, or nil.
    def bin(key) = bins.find { it.key == key.to_s }

    # The named stretches the Minutes menu offers, as [first bin, last bin].
    def stretches
      @stretches ||= { "first15" => [bin("1"), bin("15")], "break" => [bin("41"), last_of(45)],
                       "last10" => [bin("81"), bin("90")], "after90" => [bin("90+1"), last_of(90)],
                       "extra" => [bin("91"), last_of(120)] }.select { |_, (first, last)| first && last }
    end

    # The bar with the most goals, or nil when there are none.
    def busiest
      bins[counts.index(top)] if top.positive?
    end

    private

    def execute
      added = Goal.kept.where.not(stoppage_time: nil).group(:minute).maximum(:stoppage_time)
      plan = [[1, 45, :small, :big], [46, 90, :small, :big], [91, 105, :small, :small], [106, 120, :small, nil]]
      count = -1
      @segments = plan.flat_map { |first, last, gap, added_gap| stretch(first, last, gap, added_gap, added[last].to_i) }
                      .map { |segment| segment.with(bins: segment.bins.map { it.with(index: count += 1) }) }
      @bins = segments.flat_map(&:bins)
      tally = goals.reorder(nil).group(:minute, :stoppage_time).count
      @counts = bins.map { tally[[it.minute, it.stoppage]].to_i }
      @top = counts.max.to_i
    end

    def stretch(first, last, gap, added_gap, added)
      play = Segment.new(bins: (first..last).map { Bin.new(minute: it, stoppage: nil, index: nil) }, gap:)
      extra = Segment.new(bins: (1..added).map { Bin.new(minute: last, stoppage: it, index: nil) }, gap: added_gap)
      [play, (extra if added.positive?)].compact
    end

    def last_of(minute)
      bins.reverse.find { it.minute == minute }
    end
  end
end
