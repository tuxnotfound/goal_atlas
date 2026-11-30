# A small World Cup for the specs of the World Cup page: two groups of three, two semi-finals,
# the match for third place, and a final drawn 3–3 and won on penalties, with a hat-trick in it.
module MiniWorldCup
  NAMES = { "ARG" => "Argentina", "CRO" => "Croatia", "KSA" => "Saudi Arabia",
            "FRA" => "France", "MAR" => "Morocco", "DEN" => "Denmark" }.freeze

  def mini_world_cup
    tournament = create(:tournament, year: 2022, winner_team: team("ARG"), runner_up_team: team("FRA"))
    group_stage(tournament)
    knockouts(tournament)
    tournament
  end

  def team(code)
    (@mini_teams ||= {})[code] ||= create(:team, name: NAMES.fetch(code), fifa_code: code)
  end

  def player(name, code)
    (@mini_players ||= {})[name] ||= create(:player, name:, nationality_team: team(code))
  end

  def play(tournament, stage, home, away, score, date, letter: nil, **extra)
    winner = score[0] == score[1] ? extra.delete(:winner) : (score[0] > score[1] ? home : away)
    create(:match, tournament:, stage:, group_letter: letter, date: Date.new(2022, date[0], date[1]),
                   home_team: team(home), away_team: team(away), home_score: score[0], away_score: score[1],
                   winner_team: winner && team(winner), **extra)
  end

  private

  def group_stage(tournament)
    opener = play(tournament, :group_stage, "ARG", "CRO", [1, 0], [11, 22], letter: "A")
    create(:goal, match: opener, player: player("Lionel Messi", "ARG"), scoring_team: team("ARG"), minute: 2)
    play(tournament, :group_stage, "ARG", "KSA", [2, 0], [11, 26], letter: "A")
    play(tournament, :group_stage, "CRO", "KSA", [1, 0], [11, 30], letter: "A")
    play(tournament, :group_stage, "FRA", "MAR", [1, 0], [11, 22], letter: "B")
    play(tournament, :group_stage, "FRA", "DEN", [4, 0], [11, 26], letter: "B")
    play(tournament, :group_stage, "MAR", "DEN", [1, 0], [11, 30], letter: "B")
  end

  def knockouts(tournament)
    play(tournament, :semi_final, "ARG", "MAR", [2, 0], [12, 13])
    play(tournament, :semi_final, "FRA", "CRO", [2, 1], [12, 14])
    play(tournament, :third_place_playoff, "CRO", "MAR", [2, 1], [12, 17])
    final = play(tournament, :final, "ARG", "FRA", [2, 2], [12, 18], winner: "ARG", home_score_after_extra_time: 3,
                                                 away_score_after_extra_time: 3, home_penalties: 4, away_penalties: 2,
                                                 result_type: :after_penalties)
    [80, 81, 118].each do |minute|
      create(:goal, match: final, player: player("Kylian Mbappé", "FRA"), scoring_team: team("FRA"), minute:,
                    period: minute > 90 ? :extra_time_second : :second_half)
    end
  end
end

RSpec.configure { it.include MiniWorldCup }
