# The landing page's wall of faces, as Walls::BuildService last wrote it to storage/wall.
# The page reads this manifest instead of the database: who is on the wall changes only when
# a sprite is built, and each face must sit at the tile that sprite gave it.
class Wall
  Face = Data.define(:name, :slug, :team, :code, :goals, :years)

  attr_reader :sprite, :columns, :faces

  # nil until the first build. Read again whenever a build has replaced the manifest.
  def self.current
    manifest = Walls::ROOT.join("manifest.json")
    return unless manifest.exist?

    key = [manifest.to_s, manifest.mtime]
    @current, @key = new(JSON.parse(manifest.read)), key unless @key == key
    @current
  end

  def initialize(data)
    @sprite = data.fetch("sprite")
    @columns = data.fetch("columns")
    @faces = data.fetch("faces").map { Face.new(**it.symbolize_keys) }
  end

  def rows = faces.size.fdiv(columns).ceil
end
