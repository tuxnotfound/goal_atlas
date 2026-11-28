class SearchController < ApplicationController
  def index
    @search = Archive::SearchService.new(q: params[:q], only: params[:only]).tap(&:call)
  end
end
