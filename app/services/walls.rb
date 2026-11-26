# The landing page's wall of faces. Its files live in storage/, the volume that outlives a
# deploy: one sprite and the manifest that says who is on which tile. BuildService writes
# them, the Wall model reads the manifest, and WallSpritesController serves the sprite.
module Walls
  ROOT = Rails.root.join("storage", "wall")
end
