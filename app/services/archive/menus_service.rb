module Archive
  # What the menus of the matches and goals lists offer: every World Cup played, newest first; the
  # stages, from the final down, each marked when the World Cup picked never had it; and the teams,
  # one a family (West Germany's matches come with Germany), by name.
  class MenusService < ApplicationService
    STAGE_WORDS = { "final" => "Finals", "third_place_playoff" => "Third place", "semi_final" => "Semi-finals",
                    "quarter_final" => "Quarter-finals", "round_of_16" => "Round of 16", "round_of_32" => "Round of 32",
                    "second_group_stage" => "Second round", "group_stage" => "Groups" }.freeze

    Stage = Data.define(:key, :label, :missing)

    attr_accessor :tournament # the World Cup picked, if one is
    attr_reader :cups, :stages, :teams

    private

    def execute
      played = Match.kept.where.not(result_type: :scheduled)
      @cups = Tournament.kept.where(id: played.select(:tournament_id)).order(year: :desc).to_a
      had = tournament ? played.where(tournament:).distinct.pluck(:stage) : Match.stages.keys
      @stages = STAGE_WORDS.map { |key, label| Stage.new(key:, label:, missing: had.exclude?(key)) }
      @teams = families(played)
    end

    def families(played)
      ids = played.pluck(:home_team_id, :away_team_id).flatten.uniq
      Team.kept.where(id: ids).includes(:successor_team).map { it.successor_team || it }.uniq.sort_by(&:name)
    end
  end
end
