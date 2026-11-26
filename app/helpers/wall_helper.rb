# Markup for the landing page's wall of faces. The stylesheet does the layout: these helpers
# only hand it the sprite, the grid and each face's tile as custom properties.
module WallHelper
  def wall_style(wall)
    return unless wall

    "--wall-sprite: url(#{wall_sprite_path(filename: wall.sprite)}); " \
      "--wall-cols: #{wall.columns}; --wall-rows: #{wall.rows}"
  end

  # One face: a link to the player, placed on its tile by --c and --r. It stays out of the tab
  # order, because the search box is the keyboard's way to a player.
  def wall_face_tag(face, index, wall)
    link_to "", player_path(face.slug),
            class: "wall-face", tabindex: -1,
            style: "--c: #{index % wall.columns}; --r: #{index / wall.columns}",
            aria: { label: face.name },
            data: { wall_target: "face", team: face.team, code: face.code,
                    record: wall_record(face), goals: face.goals, hay: wall_hay(face) }
  end

  private

  # What the search box matches against. The name is there twice, as written and without
  # accents, so both "Šuker" and "suker" find him.
  def wall_hay(face)
    [face.name.downcase, I18n.transliterate(face.name).downcase,
     face.team.downcase, face.code.downcase, *face.years].uniq.join(" ")
  end

  def wall_record(face)
    face.goals.positive? ? pluralize(face.goals, "goal") : pluralize(face.years.size, "World Cup")
  end
end
