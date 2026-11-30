namespace :wall do
  desc "Build the landing page's wall of faces (sprite + manifest) from the selected portraits"
  task build: :environment do
    service = Walls::BuildService.new
    service.call!
    puts "Wall built: #{service.wall.faces.size} faces in #{service.wall.sprite}"
  end

  desc "Build each World Cup page's sprites of faces (scorers and stars) from the selected portraits"
  task editions: :environment do
    service = Walls::BuildEditionsService.new
    service.call!
    puts "World Cup sprites built for: #{service.built.presence&.join(', ') || 'none, nothing changed'}"
  end
end
