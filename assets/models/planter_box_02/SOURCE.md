# planter_box_02

- Asset page: https://polyhaven.com/a/planter_box_02
- Library: Poly Haven (https://polyhaven.com)
- Licence: CC0 1.0 Universal (public domain dedication), https://polyhaven.com/license
- Downloaded: 2026-12-31, glTF 1k package (albedo / OpenGL normal / arm), fetched from the Poly Haven files API
- Used in: `scripts/district/street_props.gd` (street props layer of the Alexandria corniche)

## Files and exact download URLs

- `planter_box_02_1k.gltf` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/planter_box_02/planter_box_02_1k.gltf
- `planter_box_02.bin` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/planter_box_02/planter_box_02.bin
- `textures/planter_box_02_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/planter_box_02/planter_box_02_arm_1k.jpg
- `textures/planter_box_02_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/planter_box_02/planter_box_02_diff_1k.jpg
- `textures/planter_box_02_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/planter_box_02/planter_box_02_nor_gl_1k.jpg

## Geometry
- 10944 triangles, bounding box [1.25, 0.45, 0.47] m (x,y,z), model base at y=-0.001

Poly Haven assets are CC0, so no attribution is required; this record exists so the provenance and licence of every asset in the repo is checkable.

## Low-detail variant

- Full model: 10,944 triangles.
- Derived variant: vertex clustering at a 0.05 m grid, produced in-engine by `scripts/district/mesh_lod.gd` from the CC0 original above. Nothing was downloaded for it and no third-party tool was used, so it can be rebuilt exactly by anyone from the file in this folder.
- Result: 2,284 triangles.
- Used in the street: every planter uses the derived mesh.
