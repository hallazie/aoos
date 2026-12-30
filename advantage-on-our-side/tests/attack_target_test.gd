extends SceneTree
## 验证步枪兵能绕过车辆进入射程并摧毁目标，也能通过同一攻击接口追击移动单位。

func _initialize():
    call_deferred("check")

func check():
    seed(432)
    var arena=load("res://demos/frontline.tscn").instantiate()
    arena.team_limit=1
    root.add_child(arena)
    var green=arena.troops[0]
    var red=arena.troops[1]
    assert(green.objective==arena.objectives[1] and red.objective==arena.objectives[0])
    # Isolate the full-map push from the continuously respawning defenders.
    red.attack_target(null)
    red.position.z=11.
    var crossed=false
    var damaged=false
    for i in 3200:
        await process_frame
        if arena.field.distance_to_line(green.position)>0: crossed=true
        if arena.objectives[1].health<arena.objectives[1].max_health:
            assert(green.position.distance_to(arena.objectives[1].global_position)<=green.attack_range+.01)
            assert(green.velocity.is_zero_approx())
            damaged=true
        if arena.winner!=-1: break
    assert(crossed and damaged and arena.winner==0)
    assert(arena.objectives[1].dead and green.objective==null)
    print("PASS crossed midfield, routed around cars, stopped in range and destroyed B at ",arena.elapsed)
    arena.free()
    # Same command against a moving infantry target.
    var a=load("res://prefabs/characters/infantry/rifleman/rifleman.tscn").instantiate()
    var b=load("res://prefabs/characters/infantry/rifleman/rifleman_red.tscn").instantiate()
    b.position.z=-14.
    root.add_child(a)
    root.add_child(b)
    a.spread_degrees=0.
    a.attack_target(b)
    for i in 420:
        if i<150: b.position.x+=.012
        await process_frame
        if b.dead: break
    assert(b.dead)
    print("PASS generic attack_target on moving rifleman")
    quit()
