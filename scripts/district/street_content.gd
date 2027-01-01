class_name StreetContent
extends RefCounted

## What a street is made of, in one place: the real CC0 PBR surface sets, the
## imported prop models, the low-detail derivation, and the baking that turns a
## list of instances into merged geometry.
##
## Both street builders use this: `asset_street.gd`, which renders the demo
## street, and `district_builder.gd`, which builds the district the world
## streams. Keeping it here is the point - if the two builders each carried
## their own copy, they would drift apart and the demo would stop predicting
## what the streamed world looks like.

const MeshLOD := preload("res://scripts/district/mesh_lod.gd")

## PBR surface sets. Each is a real CC0 texture set with its licence record in
## assets/textures/<name>/SOURCE.md.
const SURFACES := {
	"asphalt": {
		"albedo": "res://assets/textures/asphalt_02/asphalt_02_diff_1k.jpg",
		"normal": "res://assets/textures/asphalt_02/asphalt_02_nor_gl_1k.jpg",
		"rough": "res://assets/textures/asphalt_02/asphalt_02_rough_1k.jpg",
	},
	"pavement": {
		"albedo": "res://assets/textures/concrete_pavement/concrete_pavement_diff_1k.jpg",
		"normal": "res://assets/textures/concrete_pavement/concrete_pavement_nor_gl_1k.jpg",
		"rough": "res://assets/textures/concrete_pavement/concrete_pavement_rough_1k.jpg",
	},
	"sand": {
		"albedo": "res://assets/textures/aerial_ground_rock/aerial_ground_rock_diff_1k.jpg",
		"normal": "res://assets/textures/aerial_ground_rock/aerial_ground_rock_nor_gl_1k.jpg",
		"rough": "res://assets/textures/aerial_ground_rock/aerial_ground_rock_rough_1k.jpg",
	},
	"plaster": {
		"albedo": "res://assets/textures/plastered_wall/plastered_wall_diff_1k.jpg",
		"normal": "res://assets/textures/plastered_wall/plastered_wall_nor_gl_1k.jpg",
		"rough": "res://assets/textures/plastered_wall/plastered_wall_rough_1k.jpg",
	},
}

## Prop catalogue. `cell` is the vertex-clustering size used for the derived
## low-detail mesh; 0 keeps the full model. Each model's SOURCE.md records the
## same numbers.
const MODELS := {
	"lamp": {"path": "res://assets/models/street_lamp_01/street_lamp_01_1k.gltf", "tris": 30610, "cell": 0.05, "shadow": true},
	"bench": {"path": "res://assets/models/modular_street_seating/modular_street_seating_1k.gltf", "tris": 25156, "cell": 0.05, "shadow": false},
	"bin": {"path": "res://assets/models/metal_trash_can/metal_trash_can_1k.gltf", "tris": 13960, "cell": 0.05, "shadow": false},
	"planter": {"path": "res://assets/models/planter_box_02/planter_box_02_1k.gltf", "tris": 10944, "cell": 0.05, "shadow": false},
	"shutter": {"path": "res://assets/models/rollershutter_window_01/rollershutter_window_01_1k.gltf", "tris": 1104, "cell": 0.0, "shadow": false},
	"cafe_set": {"path": "res://assets/models/outdoor_table_chair_set_01/outdoor_table_chair_set_01_1k.gltf", "tris": 9828, "cell": 0.05, "shadow": false},
}

## Coloured mesh builder. SurfaceTool.set_color() does not reach geometry added
## with append_from(), so a mesh built that way carries no vertex colours and
## renders black under a material that uses vertex colour as albedo.
class MeshBuilder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func add(source: Mesh, xform: Transform3D, colour: Color) -> void:
		var arrays := source.surface_get_arrays(0)
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var src_i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var normal_basis := xform.basis.inverse().transposed()
		var base := verts.size()
		for i in range(src_v.size()):
			verts.append(xform * src_v[i])
			norms.append((normal_basis * src_n[i]).normalized())
			uvs.append(src_uv[i] if i < src_uv.size() else Vector2.ZERO)
			cols.append(colour)
		if src_i.is_empty():
			for i in range(src_v.size()):
				idx.append(base + i)
		else:
			for i in src_i:
				idx.append(base + i)

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


# --- materials -------------------------------------------------------------

## A real CC0 PBR surface set. `uv` is the tile count across the surface.
static func surface_material(set_name: String, uv: Vector2, normal_strength: float = 0.8,
		anisotropic: bool = true) -> StandardMaterial3D:
	var set_data: Dictionary = SURFACES.get(set_name, SURFACES["asphalt"])
	var material := StandardMaterial3D.new()
	# A texture that fails to load used to leave the material with its bare tint,
	# which reads as a pale design choice instead of a fault: the frame looks
	# deliberate and nobody is told. Every one of the three is checked and named.
	material.albedo_texture = _require_texture(set_name, "albedo", String(set_data["albedo"]))
	material.normal_enabled = true
	material.normal_texture = _require_texture(set_name, "normal", String(set_data["normal"]))
	material.normal_scale = normal_strength
	material.roughness_texture = _require_texture(set_name, "rough", String(set_data["rough"]))
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	material.roughness = 1.0
	material.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	# Anisotropic sampling across a large ground plate is a software-rasteriser
	# killer: a 1.5 km plate at a 60x uv scale stalls the frame indefinitely with
	# it on and renders immediately with it off. It buys nothing on a surface seen
	# from above, so ground plates ask for it off.
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC \
		if anisotropic else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


## Load a surface texture and refuse to carry on without it. The surface set and
## the path are both named, because "a texture is missing" is not actionable and
## "the plaster normal is missing at res://..." is.
static func _require_texture(set_name: String, slot: String, path: String) -> Texture2D:
	var texture: Texture2D = load(path)
	if texture == null:
		push_error("[street] surface set '%s' has no %s texture at %s" % [set_name, slot, path])
	return texture


## Plaster for building walls: one CC0 set, tinted per building so a street
## keeps several tones without several texture sets.
static func wall_material(tint: Color, uv: float = 3.0, anisotropic: bool = true) -> StandardMaterial3D:
	var material := surface_material("plaster", Vector2(uv, uv), 0.5, anisotropic)
	material.albedo_color = tint
	material.roughness = 1.0
	return material


# --- instances and baking --------------------------------------------------

var _instances: Dictionary = {}   ## key -> Array[Transform3D]
var _meta: Dictionary = {}        ## key -> {model, cell, shadow}
var _lod_cache: Dictionary = {}

var instance_count: int = 0
var baked_triangles: int = 0
var baked_surfaces: int = 0


## Queue one instance of a catalogue model. `cell` overrides the catalogue's
## low-detail size: 0 keeps the full model for a hero position.
func add(model_id: String, xform: Transform3D, cell: float = -1.0, casts_shadow: bool = false) -> void:
	if not MODELS.has(model_id):
		push_warning("street: unknown model %s" % model_id)
		return
	var model: Dictionary = MODELS[model_id]
	var use_cell: float = float(model["cell"]) if cell < 0.0 else cell
	var shadow: bool = casts_shadow or bool(model["shadow"])
	var key := "%s@%.3f" % [model_id, use_cell]
	if not _instances.has(key):
		_instances[key] = []
		_meta[key] = {"model": model_id, "cell": use_cell, "shadow": shadow}
	elif shadow:
		_meta[key]["shadow"] = true
	_instances[key].append(xform)
	instance_count += 1


## Bake everything queued into merged geometry under `parent`, one surface per
## material, and return the counts.
func bake(parent: Node3D) -> Dictionary:
	var tools: Dictionary = {}
	var shadow: Dictionary = {}
	baked_triangles = 0
	baked_surfaces = 0
	for key in _instances.keys():
		var meta: Dictionary = _meta[key]
		var model: Dictionary = MODELS[String(meta["model"])]
		var scene: PackedScene = load(String(model["path"]))
		if scene == null:
			push_warning("street: model missing %s" % str(model["path"]))
			continue
		var root: Node = scene.instantiate()
		var casts: bool = bool(meta["shadow"])
		for xf in _instances[key]:
			_bake_node(root, xf, tools, float(meta["cell"]))
		root.free()
		for material in tools.keys():
			shadow[material] = bool(shadow.get(material, false)) or casts
	for material in tools.keys():
		var tool: SurfaceTool = tools[material]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, material)
		var node := MeshInstance3D.new()
		node.name = "Props_%d" % baked_surfaces
		node.mesh = mesh
		if not bool(shadow.get(material, false)):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		baked_surfaces += 1
		for surface in range(mesh.get_surface_count()):
			var indices = mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			baked_triangles += (indices.size() if indices != null else 0) / 3
	return {"surfaces": baked_surfaces, "triangles": baked_triangles, "instances": instance_count}


func _lod_mesh(mesh: Mesh, cell: float) -> Mesh:
	if cell <= 0.0:
		return mesh
	if _lod_cache.has(mesh):
		return _lod_cache[mesh]
	var decimated: Mesh = MeshLOD.decimate(mesh, cell)
	_lod_cache[mesh] = decimated
	return decimated


func _bake_node(node: Node, parent_xf: Transform3D, tools: Dictionary, cell: float) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh: Mesh = _lod_mesh((node as MeshInstance3D).mesh, cell)
		if mesh != null:
			for surface in range(mesh.get_surface_count()):
				var material: Material = mesh.surface_get_material(surface)
				if material == null:
					material = (node as MeshInstance3D).get_active_material(surface)
				if material == null:
					continue
				if not tools.has(material):
					var tool := SurfaceTool.new()
					tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					tools[material] = tool
				tools[material].append_from(mesh, surface, xf)
	for child in node.get_children():
		_bake_node(child, xf, tools, cell)
