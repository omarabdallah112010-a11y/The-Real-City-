# Alexandria corner mixed-use prototype

An original four-storey corner building intended for dense mixed-use streets. The design has two public-facing elevations, a glazed shop bay, upper-floor window bays, timber shutters, continuous belt courses, repeated projecting balconies, a projecting corner balcony, side AC units, a rainwater downpipe, a shop awning, parapets and rooftop services. Opaque wall panels use the shared CC0 plaster PBR set; trim, glass and metal details use cached authored materials.

- Footprint envelope: 18 m × 16 m.
- Approximate roof datum: 13.7 m before rooftop service objects.
- Intended placement: selected dense commercial/residential intersections; not every block.
- Front and side openings are visual recesses/glazing prototypes. Ground-floor front shop access is represented as an opening in the wall panels; upper windows are not traversable.
- Collision currently covers the opaque wall panels only. Decorative frames, glazing and roof equipment are not separate collision targets.
- This is a standalone authored prototype. It is not yet registered with the OSM district selector or streamer.
- No Godot import, runtime, collision test, screenshot or Android device validation is claimed in this commit.

## Files
- `scripts/district/alexandria_corner_mixed_use.gd`
- `scenes/alexandria_corner_mixed_use.tscn`

## Collision regression

- Test script: `scripts/district/alexandria_corner_mixed_use_collision_test.gd`
- Test scene: `scenes/alexandria_corner_mixed_use_collision_test.tscn`
- Coverage: front shop entrance, upper front window bays, front masonry piers, side shopfront opening, side masonry and rear wall.
- Run command: `godot --headless --path . res://scenes/alexandria_corner_mixed_use_collision_test.tscn`
- Execution status: test files added; Godot execution and Android validation are not yet recorded.
