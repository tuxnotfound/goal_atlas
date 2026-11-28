# The small faces cut from stylized portraits for the pages that list many players. They live in
# storage/, the volume that outlives a deploy. CutService cuts them, FacesController serves them
# and FacesHelper#player_face shows them.
module Faces
  ROOT = Rails.root.join("storage", "faces")

  # Methods, not constants, so a spec can point both at temporary folders.
  def self.root = ROOT
  def self.portraits_root = Rails.root.join("storage", StylizedPortrait::STORAGE_DIR)
end
