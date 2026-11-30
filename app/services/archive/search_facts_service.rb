module Archive
  # The numbers the search page shows beside what it found. For a nation, with the teams it played
  # as before: its World Cups, titles, matches and goals. For a player: his goals and World Cups.
  # For a World Cup: its matches and goals. For a stadium: the matches played there. And for a
  # player at the top of the page, his goals, newest first.
  class SearchFactsService < ApplicationService
    GOALS_SHOWN = 6
    Nation = Data.define(:world_cups, :titles, :matches, :goals)

    attr_accessor :teams, :players, :cups, :grounds, :top
    attr_reader :nations, :player_goals, :player_cups, :cup_facts, :held, :top_goals, :top_goal_count

    private

    def execute
      @nations = teams.any? ? nation_facts : {}
      ids = players.map(&:id)
      @player_goals = Goal.kept.excluding_own_goals.where(player_id: ids).group(:player_id).count
      @player_cups = TournamentParticipation.where(player_id: ids).group(:player_id).distinct.count(:tournament_id)
      @cup_facts = cups.any? ? per_cup : {}
      @held = played.where(stadium_id: grounds.map(&:id)).group(:stadium_id).count
      @top_goals = []
      @top_goal_count = 0
      top_player_goals if top&.kind == "players"
    end

    def played = Match.kept.where.not(result_type: :scheduled)

    def final_scores = [Arel.sql("COALESCE(home_score_after_extra_time, home_score)"), Arel.sql("COALESCE(away_score_after_extra_time, away_score)")]

    def nation_facts
      canonical = Team.pluck(:id, :successor_team_id).to_h { |id, successor| [id, successor || id] }
      tally = Hash.new { |hash, key| hash[key] = { cups: Set.new, matches: 0, goals: 0 } }
      played.pluck(:tournament_id, :home_team_id, :away_team_id, *final_scores).each do |cup, home, away, home_goals, away_goals|
        [[home, home_goals], [away, away_goals]].each do |team, scored|
          entry = tally[canonical[team]]
          entry[:cups] << cup
          entry[:matches] += 1
          entry[:goals] += scored
        end
      end
      titles = Tournament.kept.where.not(winner_team_id: nil).pluck(:winner_team_id).map { canonical[it] }.tally
      tally.to_h { |id, entry| [id, Nation.new(world_cups: entry[:cups].size, titles: titles[id].to_i, matches: entry[:matches], goals: entry[:goals])] }
    end

    # { tournament_id => [matches, goals] }
    def per_cup
      list = played.where(tournament_id: cups.map(&:id))
      goals = list.group(:tournament_id).sum(Arel.sql(final_scores.join(" + ")))
      list.group(:tournament_id).count.to_h { |id, count| [id, [count, goals[id].to_i]] }
    end

    def top_player_goals
      goals = Goal.kept.excluding_own_goals.where(player: top.record).joins(:match).merge(played)
      @top_goal_count = goals.count
      @top_goals = goals.order("matches.date DESC, matches.id DESC").order(Goals::ListService::IN_MATCH).limit(GOALS_SHOWN)
                        .includes(:video_links, player: [:selected_portrait, :nationality_team], match: [:home_team, :away_team, :tournament]).to_a
    end
  end
end
