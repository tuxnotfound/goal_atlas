# Serves the small faces cut from stylized portraits. Faces::CutService cuts one on its first
# request; its name carries the portrait's, so a year of caching is safe.
class FacesController < ApplicationController
  def show
    service = Faces::CutService.new(size: params[:size], filename: params[:filename])
    raise ActionController::RoutingError, "Not Found" unless service.call

    expires_in 1.year, public: true
    send_file service.path, type: "image/webp", disposition: "inline"
  end
end
