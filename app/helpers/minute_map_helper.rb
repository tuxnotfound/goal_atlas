# The minute map on the goals list (Goals::MapMinutesService): a grid with a column a bar and a
# gap column where a stretch of play ends, so added time sits apart from the minutes before it.
module MinuteMapHelper
  AXIS = [1, 15, 30, 45, 60, 75, 90, 105, 120].freeze
  GAPS = { small: "var(--wc-mm-s)", big: "var(--wc-mm-b)" }.freeze
  LINE_STEPS = [1, 2, 5, 10, 20, 25, 50, 100, 200, 500].freeze

  def minute_map_columns(map)
    map.segments.flat_map { |segment| ["repeat(#{segment.bins.size}, minmax(0, 1fr))", GAPS[segment.gap]].compact }.join(" ")
  end

  # { bin index => grid column }, leaving a column free after each stretch that has a gap.
  def minute_map_places(map)
    column = 0
    map.segments.each_with_object({}) do |segment, places|
      segment.bins.each { places[it.index] = column += 1 }
      column += 1 if segment.gap
    end
  end

  # The labels under the map: each spans its stretch's columns.
  def minute_map_parts(map)
    places = minute_map_places(map)
    span = ->(bins) { "#{places[bins.first.index]} / #{places[bins.last.index] + 1}" }
    regular = map.segments.reject { it.bins.first.stoppage }
    added = map.segments.select { it.bins.first.stoppage && it.bins.first.minute <= 90 }
    [["First half", span.call(regular[0].bins), false], (["added", span.call(added[0].bins), true] if added[0]),
     ["Second half", span.call(regular[1].bins), false], (["added", span.call(added[1].bins), true] if added[1]),
     ["Extra time", span.call(regular[2].bins.first(1) + map.bins.last(1)), false]].compact
  end

  def minute_axis(bin) = (bin.label if bin.stoppage.nil? && AXIS.include?(bin.minute))

  # Grid lines at round numbers, two or three under the tallest bar: [[value, "bottom %"], …].
  def minute_map_lines(top)
    return [] unless top.positive?

    step = LINE_STEPS.find { top.fdiv(it) <= 3.2 } || LINE_STEPS.last
    (step..top).step(step).map { [it, "#{(it * 100.0 / top).round(2)}%"] }
  end

  def minute_bar_height(count, top) = "#{top.positive? ? (count * 100.0 / top).round(2) : 0}%"

  def minute_bar_class(bin, range, size)
    picked = range && bin.index.between?(range.first.index, range.last.index)
    ["wc-mm-col", (picked ? "is-in" : ("is-dim" if range)), bar_edge(bin.index, size)].compact.join(" ")
  end

  # A tip near either end of the map leans inward, so it stays on the page.
  def bar_edge(index, size)
    return "is-start" if index < 9

    "is-end" if index > size - 14
  end

  # "Minute 75′: 50 goals." or "From 81′ to 90′: 379 goals."
  def minute_range_said(list)
    return "Press a bar to pick a minute; drag across bars for more." unless list.range

    first, last = list.range
    where = first == last ? "Minute #{first.label}" : "From #{first.label} to #{last.label}"
    "#{where}: #{pluralize(number_with_delimiter(list.count), 'goal')}. Press a bar to pick a minute; drag across bars for more."
  end

  # The same counts in bands of five minutes, with the added minutes after each half: [[label, count], …].
  def minute_bands(map)
    by_place = map.bins.zip(map.counts)
    (1..116).step(5).flat_map do |start|
      band = [["#{start}′ to #{start + 4}′", by_place.sum { |bin, count| bin.stoppage.nil? && bin.minute.between?(start, start + 4) ? count : 0 }]]
      added = by_place.select { |bin, _| bin.stoppage && bin.minute == start + 4 }
      added.any? ? band + [["#{start + 4}′ added", added.sum(&:last)]] : band
    end
  end
end
