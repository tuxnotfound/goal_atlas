# The sprites of one World Cup's page, as Walls::BuildEditionsService last wrote them to
# storage/wall/editions: every scorer, small, and the stars, large. A face is found by the
# player's slug; a player without a portrait has no tile, and the page draws initials instead.
class EditionWall
  Sheet = Data.define(:sprite, :columns, :rows, :tiles) do
    def tile(slug) = tiles[slug]
  end

  attr_reader :key, :scorers, :stars

  # nil until the first build. Read again whenever a build has replaced the manifest.
  def self.for(year)
    path = Walls.editions_root.join("#{year}.json")
    return unless path.exist?

    @cache ||= {}
    mtime, wall = @cache[year]
    return wall if mtime == path.mtime

    @cache[year] = [path.mtime, new(JSON.parse(path.read))]
    @cache[year].last
  end

  def initialize(data)
    @key = data["key"]
    @scorers = sheet(data["scorers"])
    @stars = sheet(data["stars"])
  end

  private

  def sheet(data)
    return unless data

    Sheet.new(sprite: data.fetch("sprite"), columns: data.fetch("columns"), rows: data.fetch("rows"),
              tiles: data.fetch("slugs").each_with_index.to_h)
  end
end
