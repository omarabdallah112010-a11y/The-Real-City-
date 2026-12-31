# plastered_wall — PBR surface textures

- **Source:** Poly Haven, asset page https://polyhaven.com/a/plastered_wall
- **How obtained:** fetched from the Poly Haven files API (`https://api.polyhaven.com/files/plastered_wall`), 1k JPG variants:
  https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/plastered_wall/plastered_wall_diff_1k.jpg (albedo),
  `..._nor_gl_1k.jpg` (OpenGL-convention normal), `..._rough_1k.jpg` (roughness)
- **Resolution:** 1k (phone budget)
- **Licence:** CC0 1.0 Universal (public domain dedication) — https://polyhaven.com/license
  Commercial use, modification and redistribution are permitted without attribution. Attribution is
  recorded here so every binary in the repository has traceable provenance.
- **Downloaded:** 2026-12-31
- **Used by:** not wired into a material yet. These files landed in commit 14d4fb8 alongside the
  pavement work before they had a licence record; that is fixed here. The wall material still uses
  the procedural grain until the real set can be wired in and visually verified — with normal-mapped
  walls the software renderer could not finish a frame inside the command time limit, so the wiring
  is deferred rather than shipped unverified.
