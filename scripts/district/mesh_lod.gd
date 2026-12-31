extends RefCounted

## Vertex-clustering decimation for the imported props.
##
## The Poly Haven models are photoreal density: the street lamp is 30,610
## triangles and the bench 25,156. That is right for a hero prop and wrong for
## something repeated down a 260 m street on a phone. Clustering snaps every
## vertex to a grid, merges the vertices that land in the same cell and drops
## the triangles that collapse. It is coarse, deterministic, and needs no
## external tool, so the low-detail mesh can be rebuilt from the CC0 original
## at any time by anyone.

static func decimate(source: Mesh, cell: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for surface in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if verts.is_empty():
			continue
		var cell_key := {}
		var new_index := PackedInt32Array()
		new_index.resize(verts.size())
		var sums: Array = []
		for i in range(verts.size()):
			var key := Vector3i(
				int(round(verts[i].x / cell)),
				int(round(verts[i].y / cell)),
				int(round(verts[i].z / cell)))
			var slot: int = cell_key.get(key, -1)
			if slot == -1:
				slot = sums.size()
				cell_key[key] = slot
				sums.append({"v": Vector3.ZERO, "n": Vector3.ZERO, "uv": Vector2.ZERO, "c": 0})
			var acc: Dictionary = sums[slot]
			acc["v"] = acc["v"] + verts[i]
			acc["n"] = acc["n"] + (norms[i] if i < norms.size() else Vector3.UP)
			acc["uv"] = acc["uv"] + (uvs[i] if i < uvs.size() else Vector2.ZERO)
			acc["c"] = int(acc["c"]) + 1
			sums[slot] = acc
			new_index[i] = slot
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		out_v.resize(sums.size())
		out_n.resize(sums.size())
		out_uv.resize(sums.size())
		for slot in range(sums.size()):
			var acc: Dictionary = sums[slot]
			var count := float(acc["c"])
			out_v[slot] = acc["v"] / count
			out_n[slot] = (acc["n"] / count).normalized()
			out_uv[slot] = acc["uv"] / count
		var triangles := PackedInt32Array()
		if index.is_empty():
			for i in range(0, verts.size() - 2, 3):
				triangles.append(i); triangles.append(i + 1); triangles.append(i + 2)
		else:
			triangles = index
		var out_i := PackedInt32Array()
		for t in range(0, triangles.size() - 2, 3):
			var a := new_index[triangles[t]]
			var b := new_index[triangles[t + 1]]
			var c := new_index[triangles[t + 2]]
			if a == b or b == c or a == c:
				continue
			out_i.append(a); out_i.append(b); out_i.append(c)
		if out_i.is_empty():
			continue
		var out_arrays := []
		out_arrays.resize(Mesh.ARRAY_MAX)
		out_arrays[Mesh.ARRAY_VERTEX] = out_v
		out_arrays[Mesh.ARRAY_NORMAL] = out_n
		out_arrays[Mesh.ARRAY_TEX_UV] = out_uv
		out_arrays[Mesh.ARRAY_INDEX] = out_i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays)
		if surface < source.get_surface_count():
			out.surface_set_material(surface, source.surface_get_material(surface))
	return out
