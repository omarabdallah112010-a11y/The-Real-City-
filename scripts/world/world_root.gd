class_name WorldRoot
extends Node3D

## Assembles the world: Egypt's outline, a sea plane, the visible border wall
## and the streamer. Nothing here touches scenes/main.tscn or scripts/main.gd;
## the test scene builds this node in code so the existing prototype keeps
## running untouched.

const Geo := preload("res://scripts/world/geo_project.gd")
const BoundaryScript := preload("res://scripts/world/egypt_boundary.gd")
const RegionScript := preload("res://scripts/world/region_data.gd")
const StreamerScript := preload("res://scripts/world/world_streamer.gd")
const DistrictRegistryScript := preload("res://scripts/district/district_registry.gd")
const WeatherScript := preload("res://scripts/world/world_weather.gd")
const PoliceSystemScript := preload("res://scripts/police/police_system.gd")
const NPCPopulationScript := preload("res://scripts/npc/npc_population.gd")

# Begin in central Alexandria near Raml Station; Cairo coordinates here would
# place the player outside the launch city's intended playable area.
const SPAWN_LON := 29.9187
const SPAWN_LAT := 31.2001
const SEA_LEVEL := -60.0
const BORDER_WALL_HEIGHT := 120.0
const FAR_LAND_CELL := 8000.0
const FAR_LAND_HEIGHT := 0.0

var boundary = null
var regions = null
var districts = null
var streamer = null
var police_system: Node
var npc_population: Node
var spawn_point := Vector3.ZERO
var boundary_triangles: int = 0
var far_land_cells: int = 0
var far_land_triangles: int = 0
var load_report: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_load_data()
	_build_environment()
	_build_weather()
	_build_sea()
	_build_far_land()
	_build_border_wall()
	_build_ground_collider()
	spawn_point = Geo.lonlat_to_world3(SPAWN_LON, SPAWN_LAT)
	streamer = StreamerScript.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	streamer.setup(null, boundary, regions, districts)
	_build_police_system()
	_build_npc_population()


func _build_police_system() -> void:
	police_system = PoliceSystemScript.new()
	police_system.name = "PoliceSystem"
	add_child(police_system)


func _build_npc_population() -> void:
	npc_population = NPCPopulationScript.new()
	npc_population.name = "NPCPopulation"
	add_child(npc_population)


func report_police_incident(severity: int = 1, witnesses: int = 1) -> void:
	if police_system != null:
		police_system.report_incident(severity, witnesses)


func _load_data() -> void:
	boundary = BoundaryScript.new()
	if not boundary.load_from():
		load_report.append("boundary: FAILED to load")
	else:
		load_report.append("boundary: " + boundary.summary())
	regions = RegionScript.new()
	if not regions.load_all():
		load_report.append("regions: FAILED to load")
	else:
		load_report.append("regions: %d loaded (%s)" % [regions.regions.size(), ", ".join(regions.ids())])
	districts = DistrictRegistryScript.new()
	if districts.load_all():
		load_report.append("districts: %d loaded (%s)" % [districts.by_tile.size(), ", ".join(districts.ids())])
	else:
		load_report.append("districts: none (%s)" % ", ".join(districts.load_errors))


func attach_player(p_player: Node3D) -> void:
	if streamer != null:
		streamer.player = p_player
	if npc_population != null:
		npc_population.set_player(p_player)


func set_player_lonlat(lon: float, lat: float) -> Vector3:
	var pos := Geo.lonlat_to_world3(lon, lat)
	if streamer != null and streamer.player != null:
		streamer.player.global_position = pos
	return pos


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#2f6cae")
	sky_material.sky_horizon_color = Color("#f0cfa4")
	sky_material.sky_curve = 0.12
	sky_material.ground_bottom_color = Color("#6b5f4c")
	sky_material.ground_horizon_color = Color("#e2c39a")
	sky.sky_material = sky_material
	environment.sky = sky
	# Sky-lit ambient: shadowed faces stay blue and dark instead of flat grey.
	# A strongly blue sky ambient turned every white kerb and shadowed wall into
	# a saturated cyan band. Neutral ambient with a little sky keeps shadows
	# readable without tinting the whole street.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9a49a")
	environment.ambient_light_sky_contribution = 0.25
	environment.ambient_light_energy = 0.555
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.tonemap_white = 6.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.18
	environment.adjustment_saturation = 1.06
	environment.fog_enabled = true
	environment.fog_light_color = Color("#e6c9a8")
	environment.fog_density = 0.00005
	environment.fog_sky_affect = 0.4
	world.environment = environment
	add_child(world)

	# Low evening sun, from the sea, so facades facing the water are lit and the
	# ones facing away are in readable shadow.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-14.0, -58.0, 0.0)
	sun.light_color = Color("#ffd2a1")
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.9
	add_child(sun)


func _build_weather() -> void:
	var weather = WeatherScript.new()
	weather.name = "WorldWeather"
	weather.world_environment_path = NodePath("../WorldEnvironment")
	weather.sun_path = NodePath("../Sun")
	weather.start_weather = WeatherScript.Weather.CLEAR
	weather.transition_enabled = true
	weather.transition_seconds = 8.0
	add_child(weather)


func _build_sea() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1600000.0, 1400000.0)
	var node := MeshInstance3D.new()
	node.name = "Sea"
	node.mesh = mesh
	node.position = Vector3(0.0, SEA_LEVEL, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#1d4b6e")
	material.roughness = 0.35
	material.metallic = 0.15
	node.material_override = material
	add_child(node)


## One static mesh covering every 8 km cell of Egypt whose centre is inside the
## outline. It is the country-wide coarse stand-in: ~18k triangles in a single
## draw call, so the landmass keeps Egypt's shape at any distance and the sea
## plane never shows through the desert.
func _build_far_land() -> void:
	if boundary == null or not boundary.loaded:
		return
	var min_cell := Vector2i(
		floori(boundary.min_x / FAR_LAND_CELL),
		floori(boundary.min_z / FAR_LAND_CELL)
	)
	var max_cell := Vector2i(
		ceili(boundary.max_x / FAR_LAND_CELL),
		ceili(boundary.max_z / FAR_LAND_CELL)
	)
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var cells := 0
	for cz in range(min_cell.y, max_cell.y):
		for cx in range(min_cell.x, max_cell.x):
			var centre := Vector3(
				(float(cx) + 0.5) * FAR_LAND_CELL,
				FAR_LAND_HEIGHT,
				(float(cz) + 0.5) * FAR_LAND_CELL
			)
			if not boundary.contains_world(centre):
				continue
			var region: Dictionary = regions.region_for_world(centre)
			var colour := Color(String(region.get("color", "#c9b98f")))
			var x0 := float(cx) * FAR_LAND_CELL
			var z0 := float(cz) * FAR_LAND_CELL
			var x1 := x0 + FAR_LAND_CELL
			var z1 := z0 + FAR_LAND_CELL
			var base := vertices.size()
			vertices.append(Vector3(x0, FAR_LAND_HEIGHT, z0))
			vertices.append(Vector3(x0, FAR_LAND_HEIGHT, z1))
			vertices.append(Vector3(x1, FAR_LAND_HEIGHT, z1))
			vertices.append(Vector3(x1, FAR_LAND_HEIGHT, z0))
			for _i in range(4):
				colors.append(colour)
			indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
			cells += 1
	if cells == 0:
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "FarLand"
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	add_child(node)
	far_land_cells = cells
	far_land_triangles = cells * 2


## The world is what the player stands on: one static box under the whole
## country at the shared ground level. Tiles add their own detail on top of it.
func _build_ground_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "CountryGround"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var size := Vector3(boundary.max_x - boundary.min_x + 200000.0, 4.0,
		boundary.max_z - boundary.min_z + 200000.0)
	box.size = size
	shape.shape = box
	body.position = Vector3(
		(boundary.min_x + boundary.max_x) * 0.5,
		-2.0,
		(boundary.min_z + boundary.max_z) * 0.5)
	body.add_child(shape)
	add_child(body)


func _build_border_wall() -> void:
	var triangles := [0]
	# The border wall is a country-edge marker, not something that should cut
	# across a coastal district's horizon.
	var skip_rects: Array = []
	if districts != null:
		for coords in districts.by_tile.keys():
			var centre := Vector3((float(coords.x) + 0.5) * 1024.0, 0.0, (float(coords.y) + 0.5) * 1024.0)
			skip_rects.append(Rect2(centre.x - 2600.0, centre.z - 2600.0, 5200.0, 5200.0))
	var mesh: ArrayMesh = boundary.build_wall_mesh(BORDER_WALL_HEIGHT, triangles, skip_rects)
	boundary_triangles = int(triangles[0])
	if boundary_triangles == 0:
		return
	var node := MeshInstance3D.new()
	node.name = "EgyptBorder"
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#e8d9a8")
	material.emission_enabled = true
	material.emission = Color("#6b5a2a")
	material.emission_energy_multiplier = 0.6
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = 0.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	add_child(node)
