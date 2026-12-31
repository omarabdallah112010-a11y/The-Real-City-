# modular_street_seating

- Asset page: https://polyhaven.com/a/modular_street_seating
- Library: Poly Haven (https://polyhaven.com)
- Licence: CC0 1.0 Universal (public domain dedication), https://polyhaven.com/license
- Downloaded: 2026-12-31, glTF 1k package (albedo / OpenGL normal / arm), fetched from the Poly Haven files API
- Used in: `scripts/district/street_props.gd` (street props layer of the Alexandria corniche)

## Files and exact download URLs

- `modular_street_seating_1k.gltf` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/modular_street_seating/modular_street_seating_1k.gltf
- `modular_street_seating.bin` - https://dl.polyhaven.org/file/ph-assets/Models/gltf/4k/modular_street_seating/modular_street_seating.bin
- `textures/modular_street_seating_armrests_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_armrests_arm_1k.jpg
- `textures/modular_street_seating_armrests_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_armrests_diff_1k.jpg
- `textures/modular_street_seating_armrests_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_armrests_nor_gl_1k.jpg
- `textures/modular_street_seating_connectors_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_connectors_arm_1k.jpg
- `textures/modular_street_seating_connectors_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_connectors_diff_1k.jpg
- `textures/modular_street_seating_connectors_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_connectors_nor_gl_1k.jpg
- `textures/modular_street_seating_supports_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_supports_arm_1k.jpg
- `textures/modular_street_seating_supports_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_supports_diff_1k.jpg
- `textures/modular_street_seating_supports_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_supports_nor_gl_1k.jpg
- `textures/modular_street_seating_timber_arm_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_timber_arm_1k.jpg
- `textures/modular_street_seating_timber_diff_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_timber_diff_1k.jpg
- `textures/modular_street_seating_timber_nor_gl_1k.jpg` - https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/modular_street_seating/modular_street_seating_timber_nor_gl_1k.jpg

## Geometry
- 25156 triangles, bounding box [1.86, 0.73, 1.17] m (x,y,z), model base at y=-0.283

Poly Haven assets are CC0, so no attribution is required; this record exists so the provenance and licence of every asset in the repo is checkable.

## Low-detail variant

- Full model: 25,156 triangles.
- Derived variant: vertex clustering at a 0.05 m grid, produced in-engine by `scripts/district/mesh_lod.gd` from the CC0 original above. Nothing was downloaded for it and no third-party tool was used, so it can be rebuilt exactly by anyone from the file in this folder.
- Result: 1,978 triangles.
- Used in the street: every bench uses the derived mesh.
