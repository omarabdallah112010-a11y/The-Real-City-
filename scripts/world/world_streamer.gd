class_name WorldStreamer
extends Node3D

## Loads chunks in a square radius around the player and frees the ones that
## fall behind, with hysteresis so a player walking along a tile seam does not
## make tiles thrash.
##
## Rules:
##   * a tile is a candidate only if part of it is inside Egypt's outline;
##   * tiles within `load_radius_tiles` (Chebyshev distance) are wanted;
##   * loaded tiles are only freed past `load_radius_tiles + hysteresis_tiles`,
##     so moving one tile never frees anything;
##   * chunk builds are budgeted per frame to avoid a hitch when crossing a seam;
##   * chunk detail tier follows distance from the player, with widened
##     thresholds while a chunk already sits at that tier (LOD hysteresis).

const Geo := preload("res://scripts/world/geo_project.gd")
const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const BoundaryScript := preload("res://scripts/world/egypt_boundary.gd")
const RegionScript := preload("res://scripts/world/region_data.gd")

const TILE_SIZE := WorldChunk.TILE_SIZE

@export var load_radius_tiles: int = 2
@export var hysteresis_tiles: int = 1
@export var detail_radius_m: float = 1700.0
@export var coarse_radius_m: float = 2100.0
@export var building_lod_distance_m: float = 950.0
## Chunks freed per frame. queue_free() is deferred: the nodes are deleted at the
## end of the frame, outside every budget this script measures, and a tile
## crossing frees five chunks at once - about 30 ms of a frame that the streamer
## itself reports as almost free. One per frame spreads that deletion instead of
## paying it in a single hitch.
@export var max_chunk_frees_per_frame: int = 1
@export var max_chunk_builds_per_frame: int = 4
@export var world_seed: int = 20261231
@export var stream_enabled: bool = true

var player: Node3D = null
var boundary = null
var regions = null
var districts = null

var chunks: Dictionary = {}            ## Vector2i -> WorldChunk
var loads_total: int = 0
## Chunks loaded, counted apart from loads_total: that one also counts a district
## section finishing its stepped build, so it keeps climbing for a while after a
## bubble is complete. A test that asks "did this move load anything new" needs the
## chunk count, not a counter that is still catching up on section completions.
var chunk_loads_total: int = 0
var unloads_total: int = 0
var lod_rebuilds_total: int = 0
var off_land_tiles_seen: int = 0
var peak_loaded: int = 0
var last_tick_usec: int = 0
## Where the last tick went, in microseconds, so a hitching frame can name its
## own cost instead of being guessed at from the outside.
var last_tick_parts: Dictionary = {}
var max_tick_usec: int = 0
## How much of a district section one frame may build. A corridor block that
## swallowed a village is 250 ms built whole; at this budget it arrives over a
## handful of frames instead, and the section is not attached until it is whole.
const DISTRICT_STEP_USEC := 6000
## Section starts allowed per frame, across every chunk. The setup a section pays
## before its first budgeted slice - materials, the ground plate, and the bucket
## pass over the district - is not sliceable yet, so it is bounded here instead:
## one district's setup per frame, whatever the load asked for. A spawn then fills
## in over a few frames instead of freezing on one.
const MAX_SECTION_STARTS := 1
var _section_starts_frame: int = 0
var build_usec_tick: int = 0
var step_usec_tick: int = 0
var lods_usec_tick: int = 0
var add_usec_tick: int = 0
## The worst single chunk build since the last reset, so "the load frame" can be
## attributed to a chunk rather than guessed at.
var max_chunk_build_usec: int = 0
var max_chunk_build_part: String = ""
var max_chunk_build_coords: Vector2i = Vector2i.ZERO
var _incomplete: Array = []
var total_build_usec: int = 0
var last_lod_counts := {0: 0, 1: 0, 2: 0}

var _pending_load: Array = []
var _pending_free: Array = []
var _pending_rebuild: Array = []
var _center_tile := Vector2i.ZERO
var _have_center := false


func setup(p_player: Node3D, p_boundary, p_regions, p_districts = null) -> void:
	player = p_player
	boundary = p_boundary
	regions = p_regions
	districts = p_districts
	_have_center = false


func world_to_tile(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TILE_SIZE), floori(pos.z / TILE_SIZE))


func tile_center(coords: Vector2i) -> Vector3:
	return Vector3((float(coords.x) + 0.5) * TILE_SIZE, 0.0, (float(coords.y) + 0.5) * TILE_SIZE)


func center_tile() -> Vector2i:
	return _center_tile


func _process(_delta: float) -> void:
	if not stream_enabled or player == null:
		return
	var started := Time.get_ticks_usec()
	var tile := world_to_tile(player.global_position)
	if not _have_center or tile != _center_tile:
		_center_tile = tile
		_have_center = true
		_recompute_targets()
	_queue_lod_changes()
	_process_queues()
	_update_building_lods()
	last_tick_parts = {
		"build": build_usec_tick,
		"step": step_usec_tick,
		"lods": lods_usec_tick,
		"add": add_usec_tick,
	}
	last_tick_usec = Time.get_ticks_usec() - started
	max_tick_usec = maxi(max_tick_usec, last_tick_usec)


func _recompute_targets() -> void:
	var wanted: Array = []
	for dz in range(-load_radius_tiles, load_radius_tiles + 1):
		for dx in range(-load_radius_tiles, load_radius_tiles + 1):
			var coords := Vector2i(_center_tile.x + dx, _center_tile.y + dz)
			if chunks.has(coords):
				continue
			if not _tile_touches_land(coords):
				off_land_tiles_seen += 1
				continue
			wanted.append(coords)
	var here := player.global_position
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return tile_center(a).distance_squared_to(here) < tile_center(b).distance_squared_to(here)
	)
	_pending_load = wanted

	_pending_free.clear()
	for coords in chunks.keys():
		var distance: int = maxi(absi(coords.x - _center_tile.x), absi(coords.y - _center_tile.y))
		if distance > load_radius_tiles + hysteresis_tiles:
			_pending_free.append(coords)


func _queue_lod_changes() -> void:
	_pending_rebuild.clear()
	for coords in chunks.keys():
		var chunk = chunks[coords]
		# A district section has no detail tiers: it is built at full detail and
		# stays there. Its chunk still carries a `lod` field, and the distance
		# comparison below used to decide a far section should be COARSE, queue a
		# rebuild, rebuild it at DETAIL, and decide the same thing again next
		# frame. Every resident district section was rebuilt four times a frame,
		# which at 48 sections of a real city was 50 ms of every frame.
		if String(chunk.district_id) != "":
			continue
		var target := _lod_for_distance(player.global_position.distance_to(tile_center(coords)), chunk.lod)
		if target != chunk.lod:
			_pending_rebuild.append(coords)


func _process_queues() -> void:
	_section_starts_frame = 0
	build_usec_tick = 0
	step_usec_tick = 0
	add_usec_tick = 0
	var free_budget := max_chunk_frees_per_frame
	var still_free: Array = []
	for coords in _pending_free:
		if free_budget <= 0:
			still_free.append(coords)
			continue
		if chunks.has(coords):
			_free_chunk(coords)
			free_budget -= 1
	_pending_free = still_free

	var budget := max_chunk_builds_per_frame
	for coords in _pending_rebuild:
		if budget <= 0:
			break
		if not chunks.has(coords):
			continue
		_free_chunk(coords, false)
		var rb := Time.get_ticks_usec()
		_build_chunk(coords, false)
		build_usec_tick += Time.get_ticks_usec() - rb
		lod_rebuilds_total += 1
		budget -= 1

	while budget > 0 and not _pending_load.is_empty():
		var coords: Vector2i = _pending_load.pop_front()
		if chunks.has(coords):
			continue
		var lb := Time.get_ticks_usec()
		_build_chunk(coords)
		build_usec_tick += Time.get_ticks_usec() - lb
		budget -= 1
		# A district section costs 20-30 ms to build, so four of them in one frame
		# is a 60 ms hitch. One per frame keeps the entry spike near a single
		# section and lets the budget spread the rest.
		if districts != null and districts.has_section(coords):
			break
	# Sections that were too big for one frame finish here, a budgeted slice at a
	# time. The load is counted when the section is whole, not when it starts.
	if not _incomplete.is_empty():
		var step_started := Time.get_ticks_usec()
		var step_budget := DISTRICT_STEP_USEC
		var still: Array = []
		for coords in _incomplete:
			var chunk = chunks.get(coords)
			if chunk == null:
				continue
			if step_budget <= 0:
				still.append(coords)
				continue
			# A prepared section that has not paid its setup is started here, one
			# per frame, for the same reason as above.
			if chunk.has_method("needs_section_start") and chunk.needs_section_start():
				if _section_starts_frame >= MAX_SECTION_STARTS:
					still.append(coords)
					continue
				_section_starts_frame += 1
			var t0 := Time.get_ticks_usec()
			var done: bool = chunk.step_district(step_budget)
			step_budget -= Time.get_ticks_usec() - t0
			if done:
				loads_total += 1
			else:
				still.append(coords)
		_incomplete = still
		step_usec_tick = Time.get_ticks_usec() - step_started


func _build_chunk(coords: Vector2i, count_as_load: bool = true) -> void:
	var start_section := _section_starts_frame < MAX_SECTION_STARTS
	if districts != null and districts.has_section(coords) and start_section:
		_section_starts_frame += 1
	var chunk = ChunkScript.new()
	chunk.name = "Chunk_%d_%d" % [coords.x, coords.y]
	chunk.position = tile_center(coords)
	var region: Dictionary = regions.region_for_world(tile_center(coords)) if regions != null else {}
	var level := _lod_for_distance(player.global_position.distance_to(tile_center(coords)), -1)
	chunk.districts = districts
	chunk.district_step_usec = DISTRICT_STEP_USEC
	var build_started := Time.get_ticks_usec()
	chunk.build(coords, world_seed, region, level, start_section)
	var spent := int(Time.get_ticks_usec() - build_started)
	if spent > max_chunk_build_usec:
		max_chunk_build_usec = spent
		max_chunk_build_part = String(chunk.build_part)
		max_chunk_build_coords = coords
	var add_started := Time.get_ticks_usec()
	add_child(chunk)
	add_usec_tick += Time.get_ticks_usec() - add_started
	chunks[coords] = chunk
	if chunk.pending_district:
		_incomplete.append(coords)
	elif count_as_load:
		loads_total += 1
		chunk_loads_total += 1
	total_build_usec += chunk.build_usec
	peak_loaded = maxi(peak_loaded, chunks.size())


func _free_chunk(coords: Vector2i, count_as_unload: bool = true) -> void:
	_incomplete.erase(coords)
	var chunk = chunks.get(coords)
	if chunk == null:
		return
	chunks.erase(coords)
	remove_child(chunk)
	# Release the district payload when the last section that used it goes: a
	# city holds only the districts it is standing in.
	if districts != null and districts.has_method("note_section_freed") and String(chunk.district_id) != "":
		districts.note_section_freed(String(chunk.district_id))
	chunk.queue_free()
	if count_as_unload:
		unloads_total += 1


func _lod_for_distance(distance: float, current: int) -> int:
	var detail_limit := detail_radius_m
	var coarse_limit := coarse_radius_m
	if current == WorldChunk.Lod.DETAIL:
		detail_limit *= 1.2
	elif current == WorldChunk.Lod.COARSE:
		coarse_limit *= 1.2
	if distance <= detail_limit:
		return WorldChunk.Lod.DETAIL
	if distance <= coarse_limit:
		return WorldChunk.Lod.COARSE
	return WorldChunk.Lod.STANDIN


func _update_building_lods() -> void:
	var lods_started := Time.get_ticks_usec()
	var counts := {0: 0, 1: 0, 2: 0}
	for coords in chunks.keys():
		var chunk = chunks[coords]
		# District sections draw their own geometry; there is no near/far pair to
		# switch between, so they are left alone here for the same reason.
		if String(chunk.district_id) != "":
			# A district draws its own geometry, so any procedural box on this tile
			# is a placeholder and is hidden outright.
			chunk.set_proxy_visible(0.0, true)
			counts[chunk.lod] += 1
			continue
		var distance := player.global_position.distance_to(tile_center(coords))
		var target := 1
		if chunk.lod == WorldChunk.Lod.DETAIL:
			if chunk.building_lod == 0:
				target = 0 if distance <= building_lod_distance_m else 1
			else:
				target = 0 if distance < building_lod_distance_m * 0.85 else 1
		chunk.set_building_lod(target)
		# The near-radius rule measures to the nearest proxy box, not to the tile
		# centre. A player standing near a tile edge is 500 m from the centre of the
		# tile he is standing in and 120 m from a box inside it, so a centre-distance
		# test drew placeholder boxes right in front of the camera. The near/far
		# building LOD above stays on the tile centre: that switch is about how much
		# of the tile is on screen, not about any one box.
		chunk.set_proxy_visible(chunk.nearest_proxy_distance(player.global_position), false)
		counts[chunk.lod] += 1
	last_lod_counts = counts
	lods_usec_tick = Time.get_ticks_usec() - lods_started


## True when any of nine sample points in the tile is inside Egypt.
func _tile_touches_land(coords: Vector2i) -> bool:
	# A district section can sit on water (a corniche, a harbour) and is loaded
	# wherever the district covers the tile, not only on its home tile.
	if districts != null and districts.has_section(coords):
		return true
	if boundary == null:
		return true
	var centre := tile_center(coords)
	var offset := TILE_SIZE * 0.5
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]:
			if boundary.contains_world(Vector3(centre.x + sx * offset, 0.0, centre.z + sz * offset)):
				return true
	return false


func get_stats() -> Dictionary:
	var triangles := 0
	var buildings := 0
	var building_lod_near := 0
	var building_lod_far := 0
	var lod_detail := 0
	var lod_coarse := 0
	var lod_standin := 0
	for coords in chunks.keys():
		var chunk = chunks[coords]
		triangles += chunk.triangle_count
		buildings += chunk.building_count
		if chunk.building_lod == 0:
			building_lod_near += 1
		else:
			building_lod_far += 1
		match chunk.lod:
			WorldChunk.Lod.DETAIL:
				lod_detail += 1
			WorldChunk.Lod.COARSE:
				lod_coarse += 1
			_:
				lod_standin += 1
	return {
		"loaded": chunks.size(),
		"loads_total": loads_total,
		"unloads_total": unloads_total,
		"chunk_loads_total": chunk_loads_total,
		"lod_rebuilds_total": lod_rebuilds_total,
		"peak_loaded": peak_loaded,
		"off_land_tiles_seen": off_land_tiles_seen,
		"lod_detail": lod_detail,
		"lod_coarse": lod_coarse,
		"lod_standin": lod_standin,
		"triangles": triangles,
		"buildings": buildings,
		"building_lod_near": building_lod_near,
		"building_lod_far": building_lod_far,
		"max_tick_ms": float(max_tick_usec) / 1000.0,
		"avg_build_ms": (float(total_build_usec) / float(maxi(loads_total + lod_rebuilds_total, 1))) / 1000.0,
	}


func loaded_coords() -> Array:
	var out: Array = chunks.keys()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y == b.y:
			return a.x < b.x
		return a.y < b.y
	)
	return out
