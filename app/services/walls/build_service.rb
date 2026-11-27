require "vips"

module Walls
  # Builds the landing page's wall: picks the players, cuts each portrait down to a tile, joins
  # the tiles into one sprite and writes the manifest the page reads. A visit then costs one
  # image and no query, where linking 300 portrait files would cost 500 MB.
  class BuildService < ApplicationService
    include Tiling

    FACES = 300
    # The leading scorers fill the top rows, so they are on screen whatever the window's height.
    FRONT = 160
    COLUMNS = 25
    TILE = [104, 114].freeze
    QUALITY = 72
    SEED = 1930 # a fixed shuffle, so the same roster always builds the same sprite

    attr_reader :wall

    validate :portraits_on_disk

    private

    def execute
      ROOT.mkpath
      sprite = write_sprite
      write_manifest(sprite)
      prune(sprite)
      @wall = Wall.current
    end

    def portraits_on_disk
      errors.add(:base, "No selected portrait is on disk, so there is no wall to build") if roster.empty?
    end

    def roster
      @roster ||= begin
        ranked = portraits.sort_by { [-goals_of(it), -years_of(it).size, it.player.name, it.player_id] }.first(FACES)
        random = Random.new(SEED)
        ranked.first(FRONT).shuffle(random:) + ranked.drop(FRONT).shuffle(random:)
      end
    end

    def portraits
      StylizedPortrait.selected.joins(:player).merge(Player.kept)
                      .includes(player: :nationality_team).select(&:file_exists?)
    end

    def goals_of(portrait) = goals.fetch(portrait.player_id, 0)

    def years_of(portrait) = years.fetch(portrait.player_id, [])

    def goals
      @goals ||= Goal.kept.excluding_own_goals.group(:player_id).count
    end

    def years
      @years ||= TournamentParticipation.joins(:tournament).order("tournaments.year")
                                        .pluck(:player_id, "tournaments.year")
                                        .group_by(&:first).transform_values { it.map(&:last) }
    end

    # Named after its own bytes, so it can be cached for a year and an unchanged roster
    # writes the same file again.
    def write_sprite
      bytes = sprite_bytes(roster.map { tile(it.absolute_path, TILE) }, COLUMNS, QUALITY)
      name = "wall-#{Digest::SHA256.hexdigest(bytes).first(12)}.webp"
      ROOT.join(name).binwrite(bytes)
      name
    end

    def write_manifest(sprite)
      data = { sprite:, columns: COLUMNS, built_at: Time.current.utc.iso8601, faces: roster.map { face(it) } }
      draft = ROOT.join("manifest.json.tmp")
      draft.write(JSON.generate(data))
      draft.rename(ROOT.join("manifest.json")) # so a reader never sees half a manifest
    end

    def face(portrait)
      player = portrait.player
      team = player.nationality_team
      { name: player.name, slug: player.slug, team: team&.name.to_s, code: team&.fifa_code.to_s,
        goals: goals_of(portrait), years: years_of(portrait) }
    end

    # Keeps the sprite it just replaced: a page rendered a moment ago still points at that one.
    def prune(sprite)
      older = ROOT.glob("wall-*.webp").reject { it.basename.to_s == sprite }.sort_by(&:mtime)
      older[0...-1].each(&:delete)
    end
  end
end
