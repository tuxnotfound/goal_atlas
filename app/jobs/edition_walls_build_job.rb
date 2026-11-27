# Nightly at 03:50, after the landing page's wall. A portrait made or re-picked today is on the
# World Cup pages tomorrow.
class EditionWallsBuildJob < ApplicationJob
  queue_as :default

  def perform
    Walls::BuildEditionsService.new.call!
  end
end
