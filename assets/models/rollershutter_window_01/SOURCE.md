# rollershutter_window_01

- Asset page: https://polyhaven.com/a/rollershutter_window_01
- Library: Poly Haven (https://polyhaven.com)
- Licence: CC0 1.0 Universal (public domain dedication), https://polyhaven.com/license
- Downloaded: 2026-12-31, glTF 1k package (albedo / OpenGL normal / arm), fetched from the Poly Haven files API
- Used in: `scripts/district/street_props.gd` (street props layer of the Alexandria corniche)

## Files and exact download URLs

- `rollershutter_window_01_1k.gltf` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/rollershutter_window_01/rollershutter_window_01_1k.gltf
- `rollershutter_window_01.bin` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/rollershutter_window_01/rollershutter_window_01.bin
- `textures/rollershutter_window_01_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/rollershutter_window_01/rollershutter_window_01_arm_1k.jpg
- `textures/rollershutter_window_01_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/rollershutter_window_01/rollershutter_window_01_diff_1k.jpg
- `textures/rollershutter_window_01_graffiti_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/rollershutter_window_01/rollershutter_window_01_graffiti_diff_1k.jpg
- `textures/rollershutter_window_01_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/rollershutter_window_01/rollershutter_window_01_nor_gl_1k.jpg

## Geometry
- 1104 triangles, bounding box [2.1, 1.85, 0.3] m (x,y,z), model base at y=0.0

Poly Haven assets are CC0, so no attribution is required; this record exists so the provenance and licence of every asset in the repo is checkable.

## Low-detail variant

- Full model: 1,104 triangles.
- Derived variant: vertex clustering at a none grid, produced in-engine by `scripts/district/mesh_lod.gd` from the CC0 original above. Nothing was downloaded for it and no third-party tool was used, so it can be rebuilt exactly by anyone from the file in this folder.
- Result: 1,104 triangles.
- Used in the street: every shutter keeps the full mesh: it is already cheap and clustering smears the shutter texture.
