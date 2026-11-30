require "vips"

module Walls
  # Cuts a stylized portrait down to one tile of a sprite. Shared by the landing page's wall
  # and the World Cup pages' sprites, so every face is cut the same way.
  module Tiling
    PAPER = [254, 251, 245].freeze # the off-white the portraits are drawn on
    FRAME_INSET = 14

    private

    def tile(path, size)
      image = Vips::Image.new_from_file(path.to_s)
      image = image.flatten(background: PAPER) if image.has_alpha?
      unframed(image).thumbnail_image(size.first, height: size.last, crop: :centre).copy_memory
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

    # Joins the tiles into one webp, named after its own bytes so it can be cached for a year.
    def sprite_bytes(tiles, columns, quality)
      Vips::Image.arrayjoin(tiles, across: columns, background: PAPER).webpsave_buffer(Q: quality)
    end
  end
end
