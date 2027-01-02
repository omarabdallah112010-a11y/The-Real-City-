# Player human visual foundation

Status: first procedural human visual replacement for the prototype capsule; not final character art.

## Runtime integration
- `scripts/characters/player_human_visual.gd` builds a proportioned human silhouette from low-cost primitive meshes.
- `scripts/player.gd` now attaches this visual under PlayerVisual while retaining the existing CharacterBody3D capsule collision.
- The model includes head, hair, facial details, layered casual hoodie details (hood silhouette, drawstrings, pocket and seams), trouser pocket/stitch details, arms, hands, legs and shoes.
- The latest visual-detail pass adds geometry using shared lightweight materials; it remains a procedural placeholder rather than a textured/skinned production character.
- The scene regression now checks 23 structural visual features, including the new hoodie, hair and trouser details.
- Arm and leg pivots swing while the player is moving on the ground.

## Limitations
- This is an original low-cost procedural placeholder, not a scanned or artist-authored character.
- No skeletal skinning, facial animation, clothing simulation, texture maps, or swimming animation yet.
- Visual quality and animation must be reviewed in Godot and on Android before release.
