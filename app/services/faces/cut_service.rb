module Faces
  # Cuts a stylized portrait down to a small webp face, for the pages that show many players at
  # once: a portrait is a PNG of about 2 MB, a face a few KB. Each face is cut on its first
  # request and kept in storage/faces. Its name is the portrait's own, so a new portrait gets a
  # new face, and a face can be cached for a year.
  class CutService < ApplicationService
    include Walls::Tiling

    SIZES = { "s" => [160, 176], "l" => [360, 396] }.freeze
    NAME = /\A[a-z0-9][a-z0-9\-_]*\.webp\z/
    QUALITY = 78

    attr_accessor :size, :filename
    attr_reader :path

    validates :size, inclusion: { in: SIZES.keys }
    validates :filename, format: { with: NAME }
    validate :portrait_exists

    private

    def execute
      @path = Faces.root.join(size, filename)
      return if path.exist?

      path.dirname.mkpath
      # Written beside it and renamed, so a request that comes in meanwhile never reads half a file.
      draft = path.sub_ext(".#{SecureRandom.hex(4)}.part")
      draft.binwrite(tile(portrait, SIZES.fetch(size)).webpsave_buffer(Q: QUALITY))
      draft.rename(path)
    end

    def portrait = Faces.portraits_root.join("#{filename.delete_suffix('.webp')}.png")

    def portrait_exists
      return unless filename.to_s.match?(NAME)

      errors.add(:filename, "has no portrait") unless portrait.exist?
    end
  end
end
