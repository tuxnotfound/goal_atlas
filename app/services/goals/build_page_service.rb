module Goals
  # The page of one goal: the goals of its match in order, where it falls at its World Cup and among
  # its scorer's World Cup goals, its video, and lanes of goals like it: the same kind, the same
  # stage, the same two nations.
  class BuildPageService < ApplicationService
    SHOWN = 4 # goals in a lane
    # The order the goals came in: by day, by match, then inside the match.
    ORDER = Arel.sql("matches.date, matches.match_number ASC NULLS LAST, matches.id, goals.period, goals.minute, " \
                     "goals.stoppage_time ASC NULLS FIRST, goals.goal_order")
    CARD = [:video_links, { player: :selected_portrait, match: %i[home_team away_team tournament] }].freeze

    # One way the goal is like others. key: "tag", "type", "own_goal", "group", "stage" or "pair".
    Lane = Data.define(:key, :tag, :goals, :total)

    attr_accessor :goal
    attr_reader :match, :in_match, :cup_place, :cup_goals, :career, :video, :more_videos, :match_videos, :lanes

    validates :goal, presence: true

    def match_place = in_match.index(goal).to_i + 1
    def previous_goal = (in_match[match_place - 2] if match_place > 1)
    def next_goal = in_match[match_place]

    # Where the goal falls among its scorer's World Cup goals, from 1. Nil for an own goal.
    def career_place = career.index(goal)&.then { it + 1 }

    private

    def execute
      @match = goal.match
      @in_match = match.goals_in_order.includes(:video_links, player: :selected_portrait).to_a
      cup = kept_goals.where(matches: { tournament_id: match.tournament_id }).order(ORDER).pluck(:id)
      @cup_place = cup.index(goal.id).to_i + 1
      @cup_goals = cup.size
      @career = goal.own_goal? ? [] : careers
      @video, @more_videos = videos
      @match_videos = match.video_links.kept.active.order(:id).to_a
      @lanes = [like_lane, stage_lane, pair_lane].compact.select { it.goals.any? }
    end

    def kept_goals = Goal.kept.joins(:match).merge(Match.kept)

    def careers
      kept_goals.excluding_own_goals.where(player_id: goal.player_id)
                .includes(match: %i[home_team away_team tournament]).order(ORDER).to_a
    end

    # The video that opens at the goal is one whose start was checked; then every other link to it.
    def videos
      links = goal.video_links.kept.active.order(:id).to_a
      best = links.select(&:timestamp_validated_at).min_by { it.youtube_official? ? 0 : 1 }
      [best, links.reject { it.url == best&.url }.uniq(&:url)]
    end

    def like_lane
      tag = goal.goal_tags.min_by(&:id)
      return lane("tag", kept_goals.where(id: GoalTagging.where(goal_tag: tag).select(:goal_id)), tag:) if tag
      return lane("type", kept_goals.where(goal_type: goal.goal_type, matches: { stage: match.stage })) if goal.penalty? || goal.free_kick?

      lane("own_goal", kept_goals.where(goal_type: :own_goal)) if goal.own_goal?
    end

    # A group goal sits with the rest of its group; a knockout goal with every goal of its round.
    def stage_lane
      others = kept_goals.where.not(match_id: match.id)
      return lane("stage", others.where(matches: { stage: match.stage })) unless match.group_stage? || match.second_group_stage?

      lane("group", others.where(matches: { tournament_id: match.tournament_id, stage: match.stage, group_letter: match.group_letter }))
    end

    def pair_lane
      return unless match.home_team && match.away_team

      lane("pair", kept_goals.where(match_id: Match.kept.between(match.home_team, match.away_team).where.not(id: match.id).select(:id)))
    end

    # The goals you can watch come first, the newest first.
    def lane(key, scope, tag: nil)
      scope = scope.where.not(id: goal.id)
      shown = scope.includes(*CARD).order(watchable_first, "matches.date DESC", "goals.minute").limit(SHOWN).to_a
      Lane.new(key:, tag:, goals: shown, total: scope.count)
    end

    def watchable_first
      checked = VideoLink.kept.active.validated.where(linkable_type: "Goal").select(:linkable_id)
      Arel.sql("CASE WHEN goals.id IN (#{checked.to_sql}) THEN 0 ELSE 1 END")
    end
  end
end
