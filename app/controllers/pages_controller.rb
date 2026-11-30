class PagesController < ApplicationController
  # The informational pages: about, privacy, contact. Their words live in the views; About also
  # shows what the archive holds.
  def about
    @counts = Archive::CountService.new.tap(&:call)
  end

  def privacy; end
  def contact; end
end
