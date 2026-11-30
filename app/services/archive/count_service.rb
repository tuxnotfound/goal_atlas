module Archive
  # What the archive holds, for the About page: World Cups, matches played, goals, scorers (the
  # players with a goal that is not an own goal) and the goals with a video you can watch here.
  class CountService < ApplicationService
    attr_reader :world_cups, :matches, :goals, :scorers, :watchable

    # The share of the goals with a watchable video, as a whole percentage.
    def watchable_percent
      goals.to_i.positive? ? (watchable * 100.0 / goals).round : 0
    end

    private

    def execute
      played = Match.kept.where.not(result_type: :scheduled)
      goals = Goal.kept.joins(:match).merge(played)
      @world_cups = Tournament.kept.count
      @matches = played.count
      @goals = goals.count
      @scorers = goals.excluding_own_goals.distinct.count(:player_id)
      @watchable = goals.with_watchable_video.count
    end
  end
end
