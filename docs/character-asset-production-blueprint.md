# Character asset production blueprint — The Real City

Status: production specification for replacing the current primitive PlayerHumanVisual placeholder. This document does not claim that a finished skinned character asset exists.

## Target deliverable

Create an original, modular Egyptian/Mediterranean everyday human character suitable for close third-person gameplay and NPC reuse. The hero asset must have:
- A continuous deformation-ready body mesh with clean topology and sensible edge loops at shoulders, elbows, hips, knees, wrists, ankles, neck and face.
- One consistent humanoid skeleton and documented bone names/rest pose. The player and NPCs must share the same retargeting contract.
- Separate interchangeable head, hair, facial-hair, top, trousers, footwear and accessory meshes. Avoid floating primitive decorations as the final result.
- UVs with no unintended overlap on unique materials; mirrored overlap is allowed only for explicitly symmetric materials.
- PBR maps: base colour, tangent-space normal, roughness and optional AO packed or baked to the chosen mobile material workflow. No dependence on expensive real-time skin shaders.
- Facial construction readable at close range: eyelids, eye sockets, brows, nose bridge/tip, lips, ears, hairline and hairstyle silhouette.
- Clothing with real thickness at hems/collars, layered seams, folds, stitching and material-specific roughness. Details should be baked into normal/AO maps where geometry does not change silhouette.

## Authoring and runtime budgets

Use a high-detail source mesh for sculpting and baking, then produce at least three runtime LODs:
- LOD0: close conversation / character creator preview.
- LOD1: ordinary gameplay distance; remove hidden seam geometry and reduce small accessories.
- LOD2: crowd and far distance; simplified head/hair/clothing silhouette, no tiny buttons or lace geometry.

Do not set a triangle target without profiling. Keep material slots low, share materials and atlases across NPC variants, and use impostors only for distant crowds if visual testing supports them. Instinct owns runtime LOD selection, batching, animation, streaming and Android profiling.

## Animation contract

Provide a neutral bind pose plus idle, walk, run, turn-in-place, jump/land, sit and swim-ready clips. Root motion must be explicitly documented; gameplay movement remains controlled by the existing player controller unless integration is approved. Use additive upper-body motion only where supported by the animation stack. No clothing simulation requirement for mobile.

## Variant system

Use stable IDs, not display names, for modular parts. Build multiple distinct heads, hairstyles, skin material variants, tops, trousers and shoes. NPC combinations should be deterministic from stable NPC IDs and must avoid obvious duplicate combinations in the same nearby crowd. Body proportions remain cosmetic and must not affect health, strength, status or gameplay power.

## Validation gates

1. Source asset opens in the chosen DCC tool with no missing textures.
2. Exported glTF imports in Godot 4.3 with skeleton, skin weights, materials and animation tracks intact.
3. Automated checks validate required bones, mesh surfaces, material slots, UVs where inspectable, and expected animation names.
4. Visual review at close, normal gameplay and crowd distances; check face, hands, silhouette, clothing intersections and deformation.
5. Profile on representative Android hardware: frame time, draw calls, skinning cost, texture memory and import size.
6. Only after all gates pass may the asset be called production-ready.

## Current implementation boundary

`scripts/characters/player_human_visual.gd` remains a procedural placeholder. The eye-detail pass improves its temporary face but does not create a skinned character. Do not remove the placeholder until a tested replacement is integrated. Changes to `scripts/player.gd` or `scenes/main.tscn` require a reviewed diff and Omar's explicit approval.
