# Markup for the World Cups index and the page of one World Cup. The stylesheet in
# app/assets/tailwind/world_cups.css does the layout; these helpers only hand it words,
# classes and custom properties.
module WorldCupsHelper
  NUMBER_WORDS = %w[zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen
                    fifteen sixteen seventeen eighteen nineteen twenty].freeze
  TENS = { 20 => "twenty", 30 => "thirty" }.freeze

  def number_word(count)
    return NUMBER_WORDS[count] if count < NUMBER_WORDS.size

    tens = count / 10 * 10
    [TENS.fetch(tens, tens.to_s), (NUMBER_WORDS[count % 10] if (count % 10).positive?)].compact.join("-")
  end

  # "20 Nov to 18 Dec", or "1 to 25 Jun" inside one month. Non-breaking, so it never splits.
  def edition_dates(tournament)
    from, to = tournament.start_date, tournament.end_date
    return "" unless from && to

    start = from.month == to.month ? from.day.to_s : from.strftime("%-d %b")
    "#{start} to #{to.strftime('%-d %b')}".tr(" ", "\u00a0")
  end

  # "Kylian Mbappé, 8 goals"; "Villa, Forlán, Müller and Sneijder, 5 goals each";
  # "six players, 4 goals each".
  def top_scorers_label(edition)
    players = edition.top_scorers
    return "" if players.empty?

    names =
      if players.one? then players.first.name
      elsif players.size <= 4 then players.map { surname(it.name) }.to_sentence(last_word_connector: " and ")
      else "#{number_word(players.size)} players"
      end
    "#{names}, #{edition.top_goals}\u00a0#{'goal'.pluralize(edition.top_goals)}#{' each' unless players.one?}"
  end

  # The play mark on each row: a ring that fills with the share of goals you can watch here.
  def video_mark(edition)
    total, watchable = edition.goals, edition.watchable
    if total.positive? && watchable >= total
      { cls: "is-all", pct: 100, label: "Every goal", tip: "Video for all #{total} goals" }
    elsif watchable.positive?
      { cls: "is-some", pct: (watchable * 100.0 / total).round, label: "#{watchable} of #{total}",
        tip: "Video for #{watchable} of the #{total} goals" }
    else
      { cls: "is-none", pct: 0, label: "None yet", tip: "No goal videos yet" }
    end
  end

  # "Brazil, 5 titles: 1958, 1962, 1970, 1994, 2002." with ", three of them as West Germany".
  def champion_line(champion)
    years = champion.titles.map(&:year)
    then_names = champion.titles.map { it.winner_team.name }.reject { it == champion.team.name }
    aside = then_names.tally.map { |name, count| ", #{number_word(count)} of them as #{name}" }.join
    "#{champion.team.name}, #{pluralize(years.size, 'title')}#{aside}: #{years.to_sentence(two_words_connector: ', ', last_word_connector: ', ')}."
  end

  # Background of one face cut from a sprite: the sprite, its grid and the face's tile, as
  # custom properties the stylesheet turns into a background position.
  def sprite_style(sheet, index)
    "--sprite: url(#{wall_sprite_path(filename: sheet.sprite)}); --cols: #{sheet.columns}; " \
      "--rows: #{sheet.rows}; --c: #{index % sheet.columns}; --r: #{index / sheet.columns}"
  end

  # "Best player · Top scorer · Goalkeeper · Young player", from the awards this World Cup had.
  def awards_kicker(awards)
    singles = awards.singles.map { { "Golden Glove" => "Goalkeeper", "Best Young Player" => "Young player" }.fetch(it.award) }
    [("Best player" if awards.ball), ("Top scorer" if awards.boot), *singles].compact.join(" · ")
  end

  def initials(name)
    name.split.values_at(0, -1).uniq.map { it[0] }.join
  end

  private

  def surname(name) = name.split.last
end
