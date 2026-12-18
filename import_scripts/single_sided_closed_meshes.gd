@tool
extends EditorScenePostImport
## Import script for models: makes double-sided materials single-sided where that
## can't be seen, i.e. when every mesh using the material is closed and faces outward.
##
## Double-sided materials need their own shader versions (about 2-3 s each to compile
## in browsers on Windows), and models exported with "double sided" on often don't
## need it. Open meshes (walls, planes, a book's pages) keep double-sided rendering.


func _post_import(scene: Node) -> Object:
	var meshes_by_material := {}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.cull_mode == BaseMaterial3D.CULL_DISABLED:
				if not meshes_by_material.has(mat):
					meshes_by_material[mat] = {}
				meshes_by_material[mat][mi.mesh] = true
	var closed_cache := {}
	for mat in meshes_by_material:
		var all_closed := true
		for mesh in meshes_by_material[mat]:
			if not closed_cache.has(mesh):
				closed_cache[mesh] = is_closed_outward(mesh)
			all_closed = all_closed and closed_cache[mesh]
		if all_closed:
			mat.cull_mode = BaseMaterial3D.CULL_BACK
	return scene


## True if the mesh (all surfaces together) is closed with consistent, outward-facing
## triangles: every edge, by vertex position so UV seams don't count, is used once in
## each direction, and the enclosed volume is positive in Godot's winding.
static func is_closed_outward(mesh: Mesh) -> bool:
	var directed := {}
	var volume := 0.0
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s) if mesh is ArrayMesh else (mesh as PrimitiveMesh).get_mesh_arrays()
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx = arrays[Mesh.ARRAY_INDEX]
		var tri: PackedInt32Array = idx if idx != null and not idx.is_empty() else PackedInt32Array(range(verts.size()))
		for t in range(0, tri.size() - 2, 3):
			var p := [verts[tri[t]], verts[tri[t + 1]], verts[tri[t + 2]]]
			var keys := [_key(p[0]), _key(p[1]), _key(p[2])]
			if keys[0] == keys[1] or keys[1] == keys[2] or keys[0] == keys[2]:
				continue  # degenerate (e.g. a sphere's poles): no area, no edges
			volume += p[0].dot(p[1].cross(p[2]))
			for e in 3:
				var k: String = keys[e] + ">" + keys[(e + 1) % 3]
				directed[k] = directed.get(k, 0) + 1
	if directed.is_empty():
		return false
	for k in directed:
		var parts: PackedStringArray = k.split(">")
		if directed[k] != 1 or directed.get(parts[1] + ">" + parts[0], 0) != 1:
			return false
	# Godot's front faces wind clockwise, which gives a negative signed volume here.
	return volume < 0.0


static func _key(v: Vector3) -> String:
	return "%d,%d,%d" % [roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0)]
