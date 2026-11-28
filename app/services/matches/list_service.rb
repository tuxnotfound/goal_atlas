module Matches
  # The matches list: every World Cup match played, narrowed the way its menus ask (a World Cup, a
  # stage, a team and its opponent, how the match ended), in the order asked, as many as asked. A
  # team stands for its family: West Germany's matches are Germany's. Values the menus do not offer
  # are ignored, so a stale or hand-typed link still lists something. A stadium (from the search
  # page) narrows the list too, though no menu offers one.
  class ListService < ApplicationService
    STEP = 40
    ENDINGS = %w[regulation after_extra_time after_penalties].freeze
    TOTAL = Arel.sql("COALESCE(matches.home_score_after_extra_time, matches.home_score) + " \
                     "COALESCE(matches.away_score_after_extra_time, matches.away_score)")

    Group = Data.define(:tournament, :matches, :count, :goals)
    Record = Data.define(:won, :drawn, :lost, :scored, :conceded)

    attr_accessor :cup, :stage, :team, :vs, :ending, :stadium, :sort, :limit
    attr_reader :groups, :count, :goals, :record, :menus, :all_count, :all_goals

    def tournament
      @tournament ||= (Tournament.kept.find_by(year: cup.to_i) if cup.present?)
    end

    def team_record
      @team_record ||= canonical(team)
    end

    def opponent
      @opponent ||= (canonical(vs) if team_record)
    end

    def ground
      @ground ||= (Stadium.kept.find_by(slug: stadium) if stadium.present?)
    end

    # A stage the World Cup picked never had is ignored, so picking another World Cup never empties the list.
    def stage_value
      stage.to_s if Match.stages.key?(stage.to_s) && menus&.stages&.none? { it.key == stage.to_s && it.missing }
    end
    def ending_value = (ending.to_s if ENDINGS.include?(ending.to_s))

    # True when the list runs on without World Cup headings: ordered by goals, or one team's matches.
    def flat? = sort == "goals" || team_record.present?

    def filtered? = [tournament, stage_value, team_record, ending_value, ground].any?

    def shown = [count, wanted].min

    # False when the team and the opponent asked for never met at a World Cup at all.
    def ever_met?
      opponent.nil? || played.where(between(team_record.family_ids, opponent.family_ids)).exists?
    end

    private

    def execute
      @menus = Archive::MenusService.new(tournament:).tap(&:call)
      @all_count = played.count
      @all_goals = played.sum(TOTAL).to_i
      list = filtered
      @count = list.count
      @goals = list.sum(TOTAL).to_i
      @record = record_of(list) if team_record
      rows = ordered(list).limit(wanted).includes(:home_team, :away_team, :stadium, :tournament, goals_in_order: [:player, :video_links])
      @groups = group(rows.to_a, list)
    end

    def wanted = limit.to_i.clamp(STEP, [count, STEP].max)

    def canonical(slug)
      return if slug.blank?

      found = Team.kept.find_by(slug:)
      found&.successor_team || found
    end

    def played = Match.kept.where.not(result_type: :scheduled)

    def filtered
      list = played
      list = list.where(tournament:) if tournament
      list = list.where(stage: stage_value) if stage_value
      list = list.where(result_type: ending_value) if ending_value
      list = list.where(stadium: ground) if ground
      list = list.where("matches.home_team_id IN (:ids) OR matches.away_team_id IN (:ids)", ids: team_record.family_ids) if team_record
      list = list.where(between(team_record.family_ids, opponent.family_ids)) if opponent
      list
    end

    def between(ours, theirs)
      Match.sanitize_sql_array(["(matches.home_team_id IN (:ours) AND matches.away_team_id IN (:theirs)) OR " \
                                "(matches.home_team_id IN (:theirs) AND matches.away_team_id IN (:ours))", { ours:, theirs: }])
    end

    def ordered(list)
      case sort
      when "old" then list.order(:date, :id)
      when "goals" then list.order(Arel.sql("#{TOTAL} DESC"), date: :desc, id: :desc)
      else list.order(date: :desc, id: :desc)
      end
    end

    # One group a World Cup, or one group for a flat list. Each counts its matches and goals in the
    # whole filtered list, not only in the rows shown.
    def group(rows, list)
      return [Group.new(tournament: nil, matches: rows, count:, goals:)] if flat?

      counts = list.group(:tournament_id).count
      sums = list.group(:tournament_id).sum(TOTAL)
      rows.chunk_while { |a, b| a.tournament_id == b.tournament_id }.map do |chunk|
        id = chunk.first.tournament_id
        Group.new(tournament: chunk.first.tournament, matches: chunk, count: counts[id], goals: sums[id].to_i)
      end
    end

    def record_of(list)
      ours = team_record.family_ids
      rows = list.pluck(:home_team_id, :winner_team_id, Arel.sql("COALESCE(home_score_after_extra_time, home_score)"),
                        Arel.sql("COALESCE(away_score_after_extra_time, away_score)"))
      won = rows.count { |_, winner, _, _| ours.include?(winner) }
      drawn = rows.count { |_, winner, _, _| winner.nil? }
      scored = rows.sum { |home, _, home_goals, away_goals| ours.include?(home) ? home_goals : away_goals }
      Record.new(won:, drawn:, lost: rows.size - won - drawn, scored:, conceded: goals - scored)
    end
  end
end
