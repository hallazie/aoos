extends SceneTree
## 渲染工业园区场景并将预览图保存到 .godot/industrial_park.png。

func _initialize():
    call_deferred("render")

func render():
    root.mode = Window.MODE_WINDOWED
    root.size = Vector2i(1366,768)
    var game = preload("res://maps/industrial_park/industrial_park.tscn").instantiate()
    root.add_child(game)
    for i in 4: await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://.godot/industrial_park.png")
    quit()
