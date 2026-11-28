module FacesHelper
  # A player's face: the cut of his selected portrait laid over his initials. A player without a
  # portrait, or whose portrait file is not on this machine, shows the initials. Preload the
  # player's selected_portrait.
  def player_face(player, size: "s", class_name: "wc-avatar")
    portrait = player.selected_portrait
    face = image_tag(face_path(size:, filename: portrait.file_path.sub(/\.png\z/, ".webp")), alt: "", loading: "lazy", decoding: "async") if portrait&.file_exists?
    tag.span(class: class_name, aria: { hidden: true }) { safe_join([face_initials(player.name), face].compact) }
  end

  def face_initials(name)
    name.split.values_at(0, -1).uniq.map { it[0] }.join
  end
end
