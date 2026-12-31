# street_lamp_01

- Asset page: https://polyhaven.com/a/street_lamp_01
- Library: Poly Haven (https://polyhaven.com)
- Licence: CC0 1.0 Universal (public domain dedication), https://polyhaven.com/license
- Downloaded: 2026-12-31, glTF 1k package (albedo / OpenGL normal / arm), fetched from the Poly Haven files API
- Used in: `scripts/district/street_props.gd` (street props layer of the Alexandria corniche)

## Files and exact download URLs

- `street_lamp_01_1k.gltf` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/street_lamp_01/street_lamp_01_1k.gltf
- `street_lamp_01.bin` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/street_lamp_01/street_lamp_01.bin
- `textures/street_lamp_01_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/street_lamp_01/street_lamp_01_arm_1k.jpg
- `textures/street_lamp_01_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/street_lamp_01/street_lamp_01_diff_1k.jpg
- `textures/street_lamp_01_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/street_lamp_01/street_lamp_01_nor_gl_1k.jpg

## Geometry
- 30610 triangles, bounding box [0.7, 3.87, 0.39] m (x,y,z), model base at y=0

Poly Haven assets are CC0, so no attribution is required; this record exists so the provenance and licence of every asset in the repo is checkable.

## Low-detail variant

- Full model: 30,610 triangles.
- Derived variant: vertex clustering at a 0.05 m grid, produced in-engine by `scripts/district/mesh_lod.gd` from the CC0 original above. Nothing was downloaded for it and no third-party tool was used, so it can be rebuilt exactly by anyone from the file in this folder.
- Result: 1,112 triangles.
- Used in the street: 2 instances near the comparison camera keep the full mesh at 30,610 triangles each; the rest use the derived one.
