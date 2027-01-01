extends Node3D

## How many buildings one 6 ms slice covers, per district section.
##
## The streamer gives a section 6 ms per frame (WorldStreamer.DISTRICT_STEP_USEC).
## Before the resume fix, everything past the first slice was never built, so this
## number is the size of the part that survived: a section with more buildings
## than this lost the rest. Printed per tile so the world-wide count can be
## computed from the district files instead of guessed at.
##
##   LOSS_TILES="-81,-481,30,-248,..." godot --path . --headless \
##       res://scenes/section_loss_probe.tscn

const RegistryScript := preload("res://scripts/district/district_registry.gd")
const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const OUT := "/downloads/section_loss.log"

var _log: FileAccess = null


func _line(text: String) -> void:
	print(text)
	if _log != null:
		_log.store_line(text)
		_log.flush()


func _ready() -> void:
	_log = FileAccess.open(OUT, FileAccess.WRITE)
	var spec: String = OS.get_environment("LOSS_TILES")
	var step_usec := int(OS.get_environment("CHUNK_STEP_USEC"))
	if step_usec <= 0:
		step_usec = 6000
	var registry = RegistryScript.new()
	registry.load_all()
	var region := {"id": "loss", "biome": "urban", "color": "#c9b98f",
		"terrain_amplitude_m": 2.0, "building_density": 0.9}
	for tile_spec in spec.split(",", false):
		var bits := tile_spec.split("_")
		var coords := Vector2i(int(bits[0]), int(bits[1]))
		var chunk = ChunkScript.new()
		add_child(chunk)
		chunk.districts = registry
		chunk.district_step_usec = step_usec
		chunk.build(coords, 20261231, region, 0)
		var previous := 0
		var biggest_slice := 0
		var steps := 0
		while chunk.pending_district and steps < 100000:
			chunk.step_district(step_usec)
			# The chunk only copies the builder's count when the section finishes,
			# so a slice in progress has to be read off the builder itself.
			var builder = chunk._pending_builder
			var built: int = builder.building_count if builder != null else chunk.building_count
			biggest_slice = maxi(biggest_slice, built - previous)
			previous = built
			steps += 1
		_line("[loss] tile %s buildings %d biggest_slice %d steps %d" % [
			tile_spec, chunk.building_count, biggest_slice, steps])
		chunk.free()
	get_tree().quit(0)
