class TournamentsController < ApplicationController
  TOP_SCORERS_LIMIT = 10

  def index
    @tournaments = Tournament.kept
                              .includes(:winner_team)
                              .order(year: :desc)
  end

  def show
    @tournament = Tournament.kept.find_by!(year: params[:year])

    @prev_tournament = Tournament.kept.where("year < ?", @tournament.year).order(year: :desc).first
    @next_tournament = Tournament.kept.where("year > ?", @tournament.year).order(year: :asc).first

    @matches_by_stage = Match.kept
                             .where(tournament: @tournament)
                             .includes(:home_team, :away_team, :stadium)
                             .ordered_by_date
                             .group_by(&:stage)

    # Golden Boot leaderboard — own goals credit the opponent, so they must be
    # excluded or a defender's own goals could inflate (even top) the ranking.
    @top_scorers = Player
      .joins(goals: :match)
      .where(matches: { tournament_id: @tournament.id, discarded_at: nil })
      .where(goals:   { discarded_at: nil })
      .where.not(goals: { goal_type: Goal::GOAL_TYPES[:own_goal] })
      .group("players.id")
      .order(Arel.sql("COUNT(goals.id) DESC, players.name ASC"))
      .limit(TOP_SCORERS_LIMIT)
      .select("players.*, COUNT(goals.id) AS goals_count")

    @awards = @tournament.tournament_awards.includes(:player).ordered

    bracket = Tournaments::BuildBracketService.new(matches_by_stage: @matches_by_stage)
    bracket.call
    @bracket                 = bracket.bracket
    @group_standings         = build_group_standings(@matches_by_stage, stage_key: "group_stage")
    @group_matches           = build_group_matches(@matches_by_stage,   stage_key: "group_stage")
    @second_group_standings  = build_group_standings(@matches_by_stage, stage_key: "second_group_stage")
    @second_group_matches    = build_group_matches(@matches_by_stage,   stage_key: "second_group_stage")
  end

  private

  # Returns { "A" => [match, match, ...], "B" => [...], ... } sorted by group letter,
  # so each group's expandable card knows which fixtures belong to it. The
  # single-group case (1950's final round, no letter) becomes the "" key so the
  # view renders one untitled table.
  def build_group_matches(matches_by_stage, stage_key: "group_stage")
    matches = matches_by_stage[stage_key] || []
    return nil if matches.empty?

    matches.group_by { |m| m.group_letter.to_s }.sort.to_h
  end

  # Computes W-D-L-GF-GA-Pts rows per group_letter from group-stage matches,
  # sorted within each group by Pts desc, GD desc, GF desc.
  # Returns { "A" => [row, row, ...], "B" => [...], ... } ordered by group letter,
  # or nil if there's no data for this stage. Each row carries an :advanced flag
  # set from "did this team play any match after this stage?" — covers
  # winner-only formats (1930/1950), top-2 (modern), the 1986-1994 best-4-3rd
  # wildcard, and 1982's GS2 winners-only-advance without hardcoding rules.
  def build_group_standings(matches_by_stage, stage_key: "group_stage")
    group_matches = matches_by_stage[stage_key] || []
    return nil if group_matches.empty?

    post_stages = case stage_key
                  when "group_stage"
                    %w[second_group_stage round_of_32 round_of_16 quarter_final semi_final third_place_playoff final]
                  when "second_group_stage"
                    %w[round_of_32 round_of_16 quarter_final semi_final third_place_playoff final]
                  else
                    []
                  end

    advancing_team_ids = post_stages.flat_map { |s| matches_by_stage[s] || [] }
                                     .flat_map { |m| [m.home_team_id, m.away_team_id] }
                                     .compact
                                     .to_set

    GroupStandings.call(group_matches).transform_values do |rows|
      rows.each { |r| r[:advanced] = advancing_team_ids.include?(r[:team].id) }
      rows
    end
  end
end
