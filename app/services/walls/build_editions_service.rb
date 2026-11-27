module Walls
  # Builds two sprites for each World Cup's page: every scorer of that World Cup, small, for the
  # banner and the faces beside the goals; and its stars, large, for the awards: the award
  # winners and every scorer on the podium. A page then costs two images, where linking the
  # portraits would cost 2 MB a face. A World Cup whose scorers and portraits have not changed
  # keeps the sprites it has, so a quiet night builds nothing.
  class BuildEditionsService < ApplicationService
    include Tiling

    SCORER_TILE = [104, 114].freeze
    STAR_TILE = [240, 264].freeze
    SCORER_COLUMNS = 13
    STAR_COLUMNS = 6
    PODIUM_STEPS = 3
    QUALITY = 72

    attr_reader :built # the years whose sprites this run wrote

    private

    def execute
      Walls.editions_root.mkpath
      @built = Tournament.kept.order(:year).filter_map { build(it) }
    end

    def build(tournament)
      goals = goals_by_scorer(tournament)
      scorers = portraits(goals.keys)
      stars = portraits(star_ids(tournament, goals))
      key = Digest::SHA256.hexdigest([scorers, stars].map { |list| list.map(&:file_path) }.to_json).first(16)
      return if EditionWall.for(tournament.year)&.key == key

      write_manifest(tournament.year, key:, built_at: Time.current.utc.iso8601,
                                      scorers: sheet(tournament.year, "edition", scorers, SCORER_TILE, SCORER_COLUMNS),
                                      stars: sheet(tournament.year, "stars", stars, STAR_TILE, STAR_COLUMNS))
      tournament.year
    end

    # { player_id => goals }, the most goals first. Own goals do not count.
    def goals_by_scorer(tournament)
      Goal.kept.excluding_own_goals.joins(:match).merge(Match.kept)
          .where(matches: { tournament_id: tournament.id })
          .group(:player_id).order(Arel.sql("COUNT(*) DESC")).count
    end

    # Award winners, then everyone level with one of the three best goal totals.
    def star_ids(tournament, goals)
      floor = goals.values.uniq.first(PODIUM_STEPS).last || 1
      (tournament.tournament_awards.pluck(:player_id) + goals.select { |_, count| count >= floor }.keys).uniq
    end

    def portraits(player_ids)
      found = StylizedPortrait.selected.where(player_id: player_ids).includes(:player)
                              .select(&:file_exists?).index_by(&:player_id)
      player_ids.filter_map { found[it] }
    end

    def sheet(year, kind, portraits, size, columns)
      return if portraits.empty?

      bytes = sprite_bytes(portraits.map { tile(it.absolute_path, size) }, columns, QUALITY)
      name = "#{kind}-#{year}-#{Digest::SHA256.hexdigest(bytes).first(12)}.webp"
      Walls.editions_root.join(name).binwrite(bytes)
      prune(kind, year, name)
      { sprite: name, columns:, rows: portraits.size.fdiv(columns).ceil, slugs: portraits.map { it.player.slug } }
    end

    # Keeps the sprite it just replaced: a page rendered a moment ago still points at that one.
    def prune(kind, year, sprite)
      older = Walls.editions_root.glob("#{kind}-#{year}-*.webp").reject { it.basename.to_s == sprite }
      older.sort_by(&:mtime)[0...-1].each(&:delete)
    end

    def write_manifest(year, data)
      draft = Walls.editions_root.join("#{year}.json.tmp")
      draft.write(JSON.generate(data))
      draft.rename(Walls.editions_root.join("#{year}.json")) # so a reader never sees half a manifest
    end
  end
end
