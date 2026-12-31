# metal_trash_can

- Asset page: https://polyhaven.com/a/metal_trash_can
- Library: Poly Haven (https://polyhaven.com)
- Licence: CC0 1.0 Universal (public domain dedication), https://polyhaven.com/license
- Downloaded: 2026-12-31, glTF 1k package (albedo / OpenGL normal / arm), fetched from the Poly Haven files API
- Used in: `scripts/district/street_props.gd` (street props layer of the Alexandria corniche)

## Files and exact download URLs

- `metal_trash_can_1k.gltf` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/metal_trash_can/metal_trash_can_1k.gltf
- `metal_trash_can.bin` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/metal_trash_can/metal_trash_can.bin
- `textures/metal_trash_can_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_arm_1k.jpg
- `textures/metal_trash_can_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_diff_1k.jpg
- `textures/metal_trash_can_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_nor_gl_1k.jpg
- `textures/metal_trash_can_rust_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_rust_arm_1k.jpg
- `textures/metal_trash_can_rust_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_rust_diff_1k.jpg
- `textures/metal_trash_can_rust_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_trash_can/metal_trash_can_rust_nor_gl_1k.jpg

## Geometry
- 13960 triangles, bounding box [0.61, 0.98, 0.56] m (x,y,z), model base at y=-0.072

Poly Haven assets are CC0, so no attribution is required; this record exists so the provenance and licence of every asset in the repo is checkable.

## Low-detail variant

- Full model: 13,960 triangles.
- Derived variant: vertex clustering at a 0.05 m grid, produced in-engine by `scripts/district/mesh_lod.gd` from the CC0 original above. Nothing was downloaded for it and no third-party tool was used, so it can be rebuilt exactly by anyone from the file in this folder.
- Result: 2,760 triangles.
- Used in the street: every bin uses the derived mesh.
