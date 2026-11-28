module Goals
  # The goals list: every World Cup goal, narrowed the way its menus ask (a World Cup, a kind of
  # goal, video or not, the team that scored, a stage, part of a scorer's name) and to the minutes
  # picked on the minute map, in the order asked, as many as asked. The map itself counts the
  # goals before the pick of minutes, so it always shows what a pick would give. The list still
  # answers the older links that said tournament=, type= and tag=.
  class ListService < ApplicationService
    STEP = 50
    KINDS = %w[win pen og].freeze
    PLACE = Arel.sql("goals.minute * 100 + COALESCE(goals.stoppage_time, 0)")
    IN_MATCH = Arel.sql("goals.period, goals.minute, goals.stoppage_time ASC NULLS FIRST, goals.goal_order")

    attr_accessor :cup, :tournament, :kind, :video, :team, :stage, :q, :minutes, :from, :to, :sort, :limit, :type, :tag
    attr_reader :goals, :count, :with_video, :map, :menus, :archive

    def picked_cup
      year = cup.presence || tournament
      @picked_cup ||= (Tournament.kept.find_by(year: year.to_i) if year.present?)
    end

    def team_record = @team_record ||= (Team.kept.find_by(slug: team).then { it&.successor_team || it } if team.present?)
    def kind_value = (kind.to_s if KINDS.include?(kind.to_s))
    def video? = video.to_s == "1"
    def stage_value = (stage.to_s if Match.stages.key?(stage.to_s))
    def query = ActiveSupport::Inflector.transliterate(q.to_s.strip).downcase

    # The bins picked on the map, first and last, or nil: a named stretch, else from= and to=.
    def range
      @range ||= map.stretches[minutes.to_s] || [map.bin(from), map.bin(to)].then { |first, last| [first, last].sort_by(&:index) if first && last }
    end

    # What the Minutes menu shows: "" for all minutes, a stretch's name, or "custom" for a pick on the map.
    def minutes_choice
      return "" unless range

      map.stretches.key(range) || "custom"
    end

    def filtered? = [picked_cup, kind_value, (true if video?), team_record, stage_value, query.presence, range, type, tag].any?
    def shown = [count, wanted].min

    private

    def execute
      @archive = Archive::CountService.new.tap(&:call)
      @menus = Archive::MenusService.new(tournament: picked_cup).tap(&:call)
      base = narrowed
      @map = MapMinutesService.new(goals: base).tap(&:call)
      list = range ? base.where("#{PLACE} BETWEEN ? AND ?", range.first.place, range.last.place) : base
      @count = list.count
      @with_video = list.with_watchable_video.count
      @goals = ordered(list).limit(wanted).includes(:video_links, player: [:selected_portrait, :nationality_team],
                                                                   match: [:home_team, :away_team, :tournament]).to_a
    end

    def wanted = limit.to_i.clamp(STEP, [count, STEP].max)

    def narrowed
      list = Goal.kept.joins(:match).merge(Match.kept.where.not(result_type: :scheduled))
      list = list.where(matches: { tournament_id: picked_cup.id }) if picked_cup
      list = list.where(matches: { stage: stage_value }) if stage_value
      list = list.where(scoring_team_id: team_record.family_ids) if team_record
      list = list.with_watchable_video if video?
      list = by_kind(list)
      list = list.where(goal_type: type) if Goal.goal_types.key?(type.to_s)
      list = list.where(id: GoalTagging.joins(:goal_tag).where(goal_tags: { slug: tag }).select(:goal_id)) if tag.present?
      list = list.where(player_id: scorer_ids) if query.present?
      list
    end

    def by_kind(list)
      case kind_value
      when "win" then list.winners
      when "pen" then list.where(goal_type: :penalty)
      when "og" then list.where(goal_type: :own_goal)
      else list
      end
    end

    # Accents do not count: "muller" finds Müller.
    def scorer_ids
      Player.kept.pluck(:id, :name).select { |_, name| ActiveSupport::Inflector.transliterate(name).downcase.include?(query) }.map(&:first)
    end

    def ordered(list)
      case sort
      when "old" then list.order("matches.date ASC, matches.id ASC").order(IN_MATCH)
      when "early" then list.order(Arel.sql("#{PLACE} ASC, matches.date DESC"))
      when "late" then list.order(Arel.sql("#{PLACE} DESC, matches.date DESC"))
      else list.order("matches.date DESC, matches.id DESC").order(IN_MATCH)
      end
    end
  end
end
