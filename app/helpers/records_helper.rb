# Words for the records page: the boards keep their own titles in AllTimeRecords, which say
# "tournaments"; the page says "World Cups", and names each board the way the reader asks.
module RecordsHelper
  BOARD_WORDS = {
    goals: ["Most goals", "Career World Cup goals. Own goals do not count."],
    hat_tricks: ["Most hat-tricks", "Matches with three goals or more."],
    participations: ["Most World Cups played", "World Cups a player went to."],
    titles: ["Most World Cups won", "World Cups won with his nation."],
    matches: ["Most matches played", "World Cup matches."],
    wins: ["Most matches won", "A win on penalties counts."],
    presences: ["Most World Cups played", "World Cups the nation went to."]
  }.freeze
  TEAM_WORDS = { goals: ["Most goals scored", "Goals in every World Cup."] }.freeze
  UNITS = { goals: "goals", hat_tricks: "hat-tricks", participations: "World Cups", titles: "titles" }.freeze

  def board_title(board, nation: false) = board_words(board, nation).first
  def board_note(board, nation: false) = board_words(board, nation).last

  # "2 hat-tricks", "1 title".
  def record_unit(key, count)
    unit = UNITS.fetch(key, "")
    count == 1 ? unit.delete_suffix("s") : unit
  end

  # What the page says about a number shared by a crowd: "50 more have one."
  def crowd_line(shared)
    count = shared.crowd.count
    how_many = count == 1 ? "one" : count.to_s
    case shared.board.key
    when :participations then "#{shared.crowd.holders.size} more in the archive went to #{count == 4 ? 'four' : count}."
    when :titles then "#{shared.crowd.holders.size} more in the archive have won #{how_many}."
    else "#{shared.crowd.holders.size} more have #{how_many}."
    end
  end

  # "3 v Greece, 1994 · 3 v Jamaica, 1998"
  def hat_trick_line(hat_tricks)
    hat_tricks.map { "#{it.goals} v #{it.opponent}, #{it.year}" }.join(" · ")
  end

  # A record's bar: its length is the number against the leader's.
  def record_bar_style(count, top)
    "width: #{(count * 100.0 / [top, 1].max).round(2)}%"
  end

  private

  def board_words(board, nation)
    (nation && TEAM_WORDS[board.key]) || BOARD_WORDS.fetch(board.key, [board.title, board.note])
  end
end
