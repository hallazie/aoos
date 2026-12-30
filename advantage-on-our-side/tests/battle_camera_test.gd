extends SceneTree
## 验证相机取景、俯角、缩放边界、旋转后的平移、拖拽释放、血条显示和复位。

func _initialize():
    call_deferred("check")

func button(index,pressed=true):
    var event=InputEventMouseButton.new()
    event.button_index=index
    event.pressed=pressed
    root.push_input(event)

func drag(relative):
    var event=InputEventMouseMotion.new()
    event.relative=relative
    root.push_input(event)

func snapshot(label):
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://.godot/camera_"+label+".png")

func check():
    var demo=load("res://demos/frontline.tscn").instantiate()
    # Exercise the full 80 m camera fixture independently of demo edits.
    demo.get_node("Battlefield").field_size = Vector2(80,25)
    root.add_child(demo)
    var cam=demo.camera
    await process_frame
    assert(cam.projection==Camera3D.PROJECTION_PERSPECTIVE and cam.current)
    var start=cam.position
    for x in [-40,40]:
        for z in [-12.5,12.5]:
            for h in [0,2]:
                assert(cam.is_position_in_frustum(Vector3(x,h,z)))
    for i in 3: await process_frame
    await snapshot("wide")
    for i in 40: button(MOUSE_BUTTON_WHEEL_UP)
    for i in 60: await process_frame
    assert(cam.position.y>1. and cam.position.y<2.)
    assert(absf(cam.rotation_degrees.x+cam.close_pitch)<.1)
    var before=cam.focus
    button(MOUSE_BUTTON_RIGHT)
    drag(Vector2(35,5))
    button(MOUSE_BUTTON_RIGHT,false)
    var after=cam.focus
    assert(after.x<before.x and after.z<before.z and after.y==before.y)
    drag(Vector2(-200,20))
    assert(cam.focus==after)
    assert(demo.objectives[0].get_node("Health").global_basis.is_equal_approx(cam.global_basis))
    # Orbit a panned focus, keeping pitch, radius and height unchanged.
    var initial=cam.transform
    var offset=cam.position-after
    var turn=90./cam.orbit_sensitivity
    button(MOUSE_BUTTON_MIDDLE)
    drag(Vector2(0,125))
    assert(cam.transform.is_equal_approx(initial))
    drag(Vector2(turn,-75))
    assert(cam.focus==after)
    assert((cam.position-after).is_equal_approx(offset.rotated(Vector3.UP,-PI/2)))
    assert((-cam.basis.z).is_equal_approx((after-cam.position).normalized()))
    button(MOUSE_BUTTON_MIDDLE,false)
    var rotated=cam.transform
    drag(Vector2(170,25))
    assert(cam.transform.is_equal_approx(rotated))
    button(MOUSE_BUTTON_RIGHT)
    drag(Vector2(35,0))
    assert(cam.focus.z<after.z and is_equal_approx(cam.focus.x,after.x))
    drag(Vector2(-35,0))
    button(MOUSE_BUTTON_RIGHT,false)
    button(MOUSE_BUTTON_MIDDLE)
    drag(Vector2(-5.*turn,0))
    button(MOUSE_BUTTON_MIDDLE,false)
    assert(cam.transform.is_equal_approx(initial))
    # Pan from the cars towards the advancing A squad.
    button(MOUSE_BUTTON_RIGHT)
    for i in 6: drag(Vector2(666,-39))
    button(MOUSE_BUTTON_RIGHT,false)
    await process_frame
    await snapshot("near")
    button(MOUSE_BUTTON_RIGHT)
    drag(Vector2(-100000,100000))
    button(MOUSE_BUTTON_RIGHT,false)
    assert(cam.focus.x<=40. and cam.focus.z>=-12.5)
    button(MOUSE_BUTTON_MIDDLE)
    drag(Vector2(-turn,0))
    button(MOUSE_BUTTON_MIDDLE,false)
    var zoom_focus=cam.focus
    for i in 40: button(MOUSE_BUTTON_WHEEL_DOWN)
    for i in 60: await process_frame
    assert(absf(cam.position.y-start.y)<.01)
    assert(cam.focus==zoom_focus and absf(cam.rotation.y-PI/2)<.001)
    var home=InputEventKey.new()
    home.keycode=KEY_HOME
    home.pressed=true
    root.push_input(home)
    assert(cam.position.is_equal_approx(start))
    print("PASS overview, pitch, wheel bounds, MMB orbit, rotated RMB pan, release, health bars and Home")
    quit()
