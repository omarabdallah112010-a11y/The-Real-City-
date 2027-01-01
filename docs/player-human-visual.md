# Player human visual foundation

Status: first procedural human visual replacement for the prototype capsule; not final character art.

## Runtime integration
- `scripts/characters/player_human_visual.gd` builds a proportioned human silhouette from low-cost primitive meshes.
- `scripts/player.gd` now attaches this visual under PlayerVisual while retaining the existing CharacterBody3D capsule collision.
- The model includes head, hair, face details, shirt, trousers, arms, hands, legs and shoes.
- Arm and leg pivots swing while the player is moving on the ground.

## Limitations
- This is an original low-cost procedural placeholder, not a scanned or artist-authored character.
- No skeletal skinning, facial animation, clothing simulation, texture maps, or swimming animation yet.
- Visual quality and animation must be reviewed in Godot and on Android before release.
