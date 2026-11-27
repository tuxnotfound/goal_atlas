module Tournaments
  # The awards of a World Cup: a podium of the best players (Golden, Silver and Bronze Ball), a
  # podium of the top scorers, and the awards with one winner each (Golden Glove, Best Young
  # Player). The scorers' podium ranks by goals, so players level on goals share a step, and a
  # step names its Boot only when one player stands on it alone.
  class RankAwardsService < ApplicationService
    Step = Data.define(:place, :players, :caption, :tag)
    Podium = Data.define(:title, :subtitle, :steps, :foot)
    Single = Data.define(:award, :player)
    BALLS = %w[golden_ball silver_ball bronze_ball].freeze
    BOOTS = %w[golden_boot silver_boot bronze_boot].freeze
    SINGLES = { "golden_glove" => "Golden Glove", "best_young_player" => "Best Young Player" }.freeze
    PLACES = %w[first second third].freeze
    WORDS = %w[zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen].freeze

    attr_accessor :tournament, :goals # goals: { Player => count }, the most first, own goals left out
    attr_reader :ball, :boot, :singles, :dek

    private

    def execute
      @ball = ball_podium
      @boot = boot_podium
      @singles = awards.filter_map { Single.new(award: SINGLES[it.award_type], player: it.player) if SINGLES.key?(it.award_type) }
      @dek = [ball_sentence, boot_sentence].compact.join(" ")
    end

    def awards = @awards ||= tournament.tournament_awards.includes(player: :nationality_team).to_a

    def award(type) = awards.find { it.award_type == type }

    def ball_podium
      steps = BALLS.each_with_index.filter_map do |type, index|
        won = award(type)
        Step.new(place: index + 1, players: [won.player], caption: type.titleize, tag: nil) if won
      end
      return if steps.empty?

      Podium.new(title: "Best player", subtitle: "Golden, Silver and Bronze Ball", steps:, foot: repeat_note(steps.first))
    end

    def repeat_note(first)
      player = first.players.first
      years = TournamentAward.golden_ball.where(player:).where.not(tournament:).joins(:tournament).pluck("tournaments.year")
      return if first.place != 1 || years.empty?

      others = TournamentAward.golden_ball.group(:player_id).having("COUNT(*) > 1").count.keys - [player.id]
      "#{player.name} also won the Golden Ball in #{years.sort.to_sentence(last_word_connector: " and ")}.#{' No one else has won it more than once.' if others.empty?}"
    end

    def boot_podium
      totals = goals.values.uniq.first(PLACES.size)
      return if totals.empty?

      steps = totals.each_with_index.map { |count, index| boot_step(index + 1, count) }
      tags = steps.filter_map(&:tag)
      subtitle = tags.any? ? "#{tags.map { it.delete_suffix(' Boot') }.to_sentence(last_word_connector: " and ")} Boot" : "By goals scored"
      Podium.new(title: "Top scorer", subtitle:, steps:, foot: shared_note(steps))
    end

    def boot_step(place, count)
      boot = award(BOOTS[place - 1])&.player
      players = goals.select { |_, goals| goals == count }.keys.sort_by { [it == boot ? 0 : 1, it.name] }
      tag = BOOTS[place - 1].titleize if players.one? && players.first == boot
      Step.new(place:, players:, caption: "#{count} #{'goal'.pluralize(count)}#{' each' if players.many?}", tag:)
    end

    def shared_note(steps)
      shared = steps.find { it.players.many? }
      return unless shared

      names = shared.players.size <= 3 ? shared.players.map(&:name).to_sentence(last_word_connector: " and ") : "#{word(shared.players.size).capitalize} players"
      "#{names} scored #{word(goals[shared.players.first])} each, so they share #{PLACES[shared.place - 1]}."
    end

    def ball_sentence
      return unless (golden = award("golden_ball"))

      "#{golden.player.name} was the best player."
    end

    def boot_sentence
      first, second = boot&.steps
      return unless first
      return "#{first.players.map(&:name).to_sentence(last_word_connector: " and ")} were the top scorers with #{word(goals[first.players.first])} goals each." if first.players.many?

      lead = goals[first.players.first] - (second ? goals[second.players.first] : 0)
      ahead = second && (second.players.one? ? second.players.first.name.split.last : "anyone else")
      "#{first.players.first.name} was the top scorer with #{word(goals[first.players.first])} goals#{", #{word(lead)} more than #{ahead}" if ahead}."
    end

    def word(count) = WORDS[count] || count.to_s
  end
end
