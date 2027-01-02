# Blender asset pipeline — Alexandria Walk-up 01

## First authored Blender asset

The first asset in the Blender workflow is `alexandria_walkup_01`: an original,
five-storey mixed-use residential building based on common contemporary
Alexandria street typologies. It is not a copy of a specific property.

The generator is `tools/blender/create_alexandria_walkup.py`. It builds:
- stepped and offset building masses rather than a single plain cuboid;
- a ground-floor shop shutter and a separate residential entrance;
- deep window reveals, stone lintels and sills, varied balcony placement and
  individual metal balusters;
- selected split air-conditioning units, facade pilasters and floor bands;
- a roof parapet, stair headhouse, water tanks and service pipe.

## Generate and export

Use Blender 4.x with its bundled Python and glTF exporter:

```bash
blender --background --python tools/blender/create_alexandria_walkup.py
```

Expected output:

```text
assets/models/alexandria_walkup_01/alexandria_walkup_01.glb
```

The exported GLB is the visual asset. Godot should own runtime collision,
streaming, interaction and LOD selection. Do not use the detailed visual mesh
as a complex per-triangle collision mesh; create a small number of footprint-
and opening-aware collision primitives in Godot so the shopfront and entrance
remain passable.

## Validation gates

Before integrating into a streamed district:
1. Run the generator in Blender 4.x and confirm the GLB is produced.
2. Open the GLB in Godot 4.3 and check scale, front direction, material slots,
   normals and import warnings.
3. Inspect the ground-floor shop and residential doorway from player height.
4. Add a low-cost collision shell that preserves both openings.
5. Produce at least a medium and distant LOD; verify silhouettes and balcony
   readability at target camera distances.
6. Measure draw calls, triangles, memory and frame time on Android hardware.

## Current verification

The generator and pipeline specification are committed as source. Blender is
not available in the current execution environment, so no GLB has yet been
generated, imported into Godot, rendered, or tested on Android. Do not treat
the asset as integrated into the playable world until those checks pass.


## Generator export hardening (2027-01-02)

- Roof tank cylinders and lids are now explicitly assigned to the asset collection.
- All asset objects are parented beneath the named root pivot, so the exported model has a consistent hierarchy.
- glTF export is restricted to the asset collection selection rather than exporting every scene object.
- The generator now raises an error if the expected GLB is missing or empty after export.
- These are source-level changes only. They have not yet been executed in Blender, and the GLB remains ungenerated until a Blender 4.x run is performed.


## GLB validation utility (2027-01-02)

Run the standard-library structural validator after Blender exports the asset:

\`\`\`bash
python3 tools/blender/validate_alexandria_glb.py
\`\`\`

It checks the GLB v2 header and declared file length, parses the JSON chunk, verifies scene/node/mesh presence, checks the named import root and key building components, and reports a triangle estimate from mesh accessors. It does not replace a Blender import check, Godot import test, visual review, collision review, or Android performance test.

The validator has been added but cannot pass against the repository yet because the GLB has not been generated. The current execution environment has no Blender binary, so export and engine validation remain pending.
