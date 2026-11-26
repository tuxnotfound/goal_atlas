# Nightly at 03:40, after the backups. A portrait made or re-picked today is on the wall tomorrow.
class WallBuildJob < ApplicationJob
  queue_as :default

  def perform
    Walls::BuildService.new.call!
  end
end
