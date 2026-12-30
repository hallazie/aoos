extends SceneTree
## 导出步枪兵静止和移动瞄准时的预览图，保存到工程的 .godot 目录。

func _initialize():
	call_deferred("render")

func render():
	var demo=load("res://demos/rifleman_demo.tscn").instantiate()
	root.add_child(demo)
	demo.status.hide()
	demo.set_process(false)
	demo.camera.size=2.28
	demo.camera.position=Vector3(4,2.18,-5)
	demo.camera.look_at(Vector3(0,.85,-.22))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/preview.png")
	demo.unit.set_motion(Vector3.RIGHT, Vector3.FORWARD, true)
	for i in 20: demo.unit._update_pose(.016)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/aim.png")
	quit()

