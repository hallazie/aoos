extends SceneTree
## 将 Blender 导出的汽车三角面转换为带顶点色的车身和车轮网格，保留场景节点与碰撞体。

const DIR := "res://prefabs/vehicles/hatchback/"

func _initialize():
	var path := ProjectSettings.globalize_path("res://").path_join("../art/hatchback/hatchback.json")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.has_all(["body", "wheel"]):
		push_error("请先在 Blender 中导出汽车网格")
		quit(1)
		return
	for part in ["body", "wheel"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for triangle in data[part]:
			st.set_color(Color(triangle[0]))
			for i in range(1, 4):
				var p = triangle[i]
				st.add_vertex(Vector3(p[0], p[1], p[2]))
		st.generate_normals()
		st.index()
		var mesh := st.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .56
		mesh.surface_set_material(0, mat)
		print(part, " ", mesh.get_faces().size() / 3)
		if ResourceSaver.save(mesh, DIR + part + ".res") != OK:
			quit(1)
			return
	quit()

