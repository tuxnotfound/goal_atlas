# Serves the wall's sprite from storage/wall, where Walls::BuildService writes it. The file
# name carries a digest of its bytes, so a year of caching is safe: a new build has a new name.
#
# The name in the URL is only compared with the sprites that exist. It never becomes part of
# a path, so it cannot reach outside the folder.
class WallSpritesController < ApplicationController
  def show
    path = Walls::ROOT.glob("wall-*.webp").find { it.basename.to_s == params[:filename] }
    raise ActionController::RoutingError, "Not Found" unless path

    expires_in 1.year, public: true
    send_file path, type: "image/webp", disposition: "inline"
  end
end
