# aerial_ground_rock — PBR surface textures

- **Source:** Poly Haven, asset page https://polyhaven.com/a/aerial_ground_rock
- **Files:** `aerial_ground_rock_diff_1k.jpg` (albedo), `aerial_ground_rock_nor_gl_1k.jpg`
  (OpenGL-convention normal), `aerial_ground_rock_rough_1k.jpg` (roughness), downloaded from
  https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/aerial_ground_rock/
- **Resolution:** 1k (phone budget, same as the asphalt, pavement and plaster sets)
- **Licence:** CC0 1.0 Universal (public domain dedication) — https://polyhaven.com/license
  Commercial use, modification and redistribution are permitted without attribution. The
  attribution is recorded here anyway so every texture in the repository has traceable provenance.
- **Downloaded:** 2027-01-01
- **Used by:** `scripts/district/osm_district.gd`, the open-ground plate under terrain that has no
  buildings on it, registered as `sand` in `scripts/district/street_content.gd`. It replaces a flat
  sand tone, which itself replaced the paving set: the paving joints repeated every 60 m across a
  field and read as a lattice of straight lines. Dry ground with grit has no joints to line up, so
  it does not draw a grid at any scale.
