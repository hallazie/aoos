extends SceneTree
## 验证出生线独立调宽与旋转、场地平移、车辆布置、空场地和斜向战线。

const FRONT=preload("res://demos/frontline.tscn")

func _initialize():
    call_deferred("check")

func check():
    seed(987)
    var demo=FRONT.instantiate()
    var a=demo.get_node("SpawnA")
    var b=demo.get_node("SpawnB")
    a.position=Vector3(-8,0,-3)
    a.width=4.
    a.rotation.y=-.48
    b.position=Vector3(12,0,5)
    b.width=8.
    b.rotation.y=-.19
    var board=demo.get_node("Battlefield")
    board.position=Vector3(2,-.24,1)
    board.field_size=Vector2(30,19)
    var car=demo.get_node("Cover/CarA")
    car.position=Vector3(-2,0,-.7)
    car.rotation.y=-.5
    for obj in demo.get_node("Cover").get_children():
        if obj!=car: obj.free()
    root.add_child(demo)
    assert(demo.troops.size()==6)
    assert(board.midpoint.is_equal_approx(Vector3(2,0,1)))
    assert(board.axis.is_equal_approx((b.position-a.position).normalized()))
    assert(board.mesh.size.x==30 and a.mesh.get_aabb().size.z<4.1)
    assert(demo.cover.cars.size()==1 and demo.cover.slots.size()==4)
    assert(demo.cover.slots[0].origin.is_equal_approx(car.transform*Vector3(-1.99,0,-1.47)))
    for side in 2:
        var zone=demo.spawns[side]
        demo._spawn(side,.5)
        assert(demo.troops.back().position.distance_to(zone.position)>zone.width*.499)
    for unit in demo.troops:
        var zone=demo.spawns[unit.team]
        var local=zone.to_local(unit.position)
        assert(absf(local.x)<.001 and absf(local.z)<=zone.width*.5+.001)
    for i in 420:
        await process_frame
        for unit in demo.troops:
            assert(unit.objective==demo.objectives[1-unit.team])
            assert(board.bounds.grow(.001).has_point(Vector2(unit.position.x,unit.position.z)))
    demo.free()
    demo=FRONT.instantiate()
    for obj in demo.get_node("Cover").get_children(): obj.free()
    demo.get_node("SpawnA").position=Vector3(0,0,5)
    demo.get_node("SpawnB").position=Vector3(0,0,-5)
    # Keep both targets active for the full movement check on this short map.
    for side in ["SpawnA","SpawnB"]:
        demo.get_node(side).rotation.y=PI*.5
        demo.get_node(side+"/Cube").max_health=10000
    root.add_child(demo)
    assert(demo.cover.slots.is_empty())
    assert(demo.field.axis.is_equal_approx(Vector3.FORWARD))
    for i in 180: await process_frame
    for unit in demo.troops:
        assert(unit.objective==demo.objectives[1-unit.team])
    print("PASS independent spawn widths, rotated lines, shifted field, car placement, empty layout and diagonal frontline")
    quit()
