require "vips"

module Walls
  # Builds the landing page's wall: picks the players, cuts each portrait down to a tile, joins
  # the tiles into one sprite and writes the manifest the page reads. A visit then costs one
  # image and no query, where linking 300 portrait files would cost 500 MB.
  class BuildService < ApplicationService
    FACES = 300
    # The leading scorers fill the top rows, so they are on screen whatever the window's height.
    FRONT = 160
    COLUMNS = 25
    TILE = [104, 114].freeze
    QUALITY = 72
    PAPER = [254, 251, 245].freeze # the off-white the portraits are drawn on
    SEED = 1930 # a fixed shuffle, so the same roster always builds the same sprite
    FRAME_INSET = 14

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
      tiles = roster.map { tile(it.absolute_path) }
      bytes = Vips::Image.arrayjoin(tiles, across: COLUMNS, background: PAPER).webpsave_buffer(Q: QUALITY)
      name = "wall-#{Digest::SHA256.hexdigest(bytes).first(12)}.webp"
      ROOT.join(name).binwrite(bytes)
      name
    end

    def tile(path)
      image = Vips::Image.new_from_file(path.to_s)
      image = image.flatten(background: PAPER) if image.has_alpha?
      unframed(image).thumbnail_image(TILE.first, height: TILE.last, crop: :centre).copy_memory
    end

    # Some portraits still carry the thin frame the image model drew around the picture, with
    # blank paper outside it. On a wall of tiles that frame reads as a stray border, so cut
    # inside it.
    def unframed(image)
      left, top, width, height = image.find_trim(threshold: 20, background: image.getpoint(1, 1))
      return image unless left > 3 && height > 4 * FRAME_INSET && frame_line?(image, left, top, height)

      open_bottom = top + height >= image.height - 4 # the picture usually runs off the bottom edge
      image.crop(left + FRAME_INSET, top + FRAME_INSET, width - 2 * FRAME_INSET,
                 height - (open_bottom ? 1 : 2) * FRAME_INSET)
    end

    # A frame is a dark line down the left edge of the drawn area. A portrait without one has
    # paper there, beside the head.
    def frame_line?(image, left, top, height)
      strip = image.crop(left - 2, top + 12, 10, height / 2).colourspace(:b_w)
      strip.shrinkv(strip.height).min < 77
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
