# The walls of faces. Their files live in storage/, the volume that outlives a deploy: the landing
# page's sprite and the manifest that says who is on which tile, and under editions/ the sprites
# of each World Cup's page. BuildService and BuildEditionsService write them, the Wall and
# EditionWall models read the manifests, and WallSpritesController serves the sprites.
module Walls
  ROOT = Rails.root.join("storage", "wall")

  # A method, not a constant, so a spec that points ROOT at a temporary folder moves this too.
  def self.editions_root = ROOT.join("editions")
end
