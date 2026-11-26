namespace :wall do
  desc "Build the landing page's wall of faces (sprite + manifest) from the selected portraits"
  task build: :environment do
    service = Walls::BuildService.new
    service.call!
    puts "Wall built: #{service.wall.faces.size} faces in #{service.wall.sprite}"
  end
end
