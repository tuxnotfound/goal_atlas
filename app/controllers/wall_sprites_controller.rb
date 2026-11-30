# Serves the sprites of faces from storage/wall: the landing page's wall, and under editions/
# each World Cup page's. Walls::BuildService and Walls::BuildEditionsService write them. The file
# name carries a digest of its bytes, so a year of caching is safe: a new build has a new name.
#
# The name in the URL is only compared with the sprites that exist. It never becomes part of
# a path, so it cannot reach outside the folder.
class WallSpritesController < ApplicationController
  def show
    sprites = Walls::ROOT.glob("wall-*.webp") + Walls.editions_root.glob("*.webp")
    path = sprites.find { it.basename.to_s == params[:filename] }
    raise ActionController::RoutingError, "Not Found" unless path

    expires_in 1.year, public: true
    send_file path, type: "image/webp", disposition: "inline"
  end
end
