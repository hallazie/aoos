extends SceneTree
## 检查双方 SWAT 的真实转向、视锥边界和行军中的分区覆盖、错峰换向及减员补位。

const Green = preload("res://prefabs/characters/infantry/swat/swat.tscn")
const Red = preload("res://prefabs/characters/infantry/swat/swat_red.tscn")
const Intent = preload("res://strategy/squads/member_intent.gd")

func _initialize():
    call_deferred("check")

func check():
    var arena := Node3D.new()
    root.add_child(arena)
    arena.rotation.y = .8
    var a = Green.instantiate()
    var b = Red.instantiate()
    arena.add_child(a)
    arena.add_child(b)
    for u in [a,b]:
        var enemy = b if u==a else a
        u.position = Vector3.ZERO
        for angle in [69.,71.,180.]:
            enemy.position = Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(angle))*6.
            assert((u.sensor.choose(u,[enemy],null,null)==enemy)==(angle<70.))
        u.set_motion(Vector3.ZERO,arena.global_basis*Vector3.BACK)
        assert(u.sensor.choose(u,[enemy],null,null)==null)
        u.preview_idle(.6)
        assert(u.sensor.choose(u,[enemy],null,null)==enemy)
    print("PASS both teams, rotated battlefield, sight cone and actual turn")
    a.position = Vector3.ZERO
    b.spawn_projectiles = false
    b.configure_battle([a,b],null,2.,.1)
    a.move_to(Vector3.FORWARD*20.,false)
    a.set_motion(Vector3.ZERO,arena.global_basis*Vector3.FORWARD,false)
    a.preview_idle(.6)
    var back := arena.global_basis*Vector3.BACK
    var shot := Transform3D(Basis.IDENTITY,back*(a.hearing_range+.1))
    b.fire_weapon(shot,shot.origin)
    assert(a.facing.dot(back)<-.99)
    shot.origin = back*(a.hearing_range-.1)
    b.fire_weapon(shot,shot.origin)
    assert(a.facing.dot(back)>.99 and a.sensor.visible.is_empty())
    for i in 36: await physics_frame
    assert(a.sight_forward().dot(back)>.99 and a.opponent==null and a.position.z<-.5)
    a.hearing_range = 0.
    a.take_damage(1,a.global_position,Vector3.LEFT*23.)
    assert(a.facing==Vector3.RIGHT)
    a.hearing_range = 24.
    b.fire_weapon(shot,shot.origin)
    assert(a.facing==Vector3.RIGHT)
    for i in 110: await physics_frame
    assert(a.sight_forward().dot(back)<-.99)
    print("PASS broadcast, hearing range, damage priority and return to march")
    arena.free()
    var scan := preload("res://strategy/squads/march_scan.gd").new()
    var alive := []
    for p in [Vector3(1,0,-1),Vector3(-1,0,-1),Vector3(1,0,1),Vector3(-1,0,1),Vector3(0,0,2),Vector3(0,0,-2)]:
        var u = Green.instantiate()
        root.add_child(u)
        u.position = p
        u.move_to(p+Vector3.FORWARD*60.,false)
        alive.append(u)
    for count in [6,4,3,2,1]:
        var last := {}
        var previous := {}
        var covered := {}
        var line := alive.duplicate()
        line.sort_custom(func(x,y): return x.position.z<y.position.z)
        for tick in 55:
            var center := Vector3.ZERO
            for u in alive:
                center += u.position/count
                u.apply_intent(Intent.new(Intent.Role.ADVANCE))
            scan.update(alive,center,.2)
            assert(line.front().intent.scan_direction==Vector3.FORWARD)
            if count>1: assert(line.back().intent.scan_direction==Vector3.BACK)
            if count==6:
                for u in alive.slice(0,4):
                    var d: Vector3 = u.intent.scan_direction
                    assert(d.x*u.position.x>0. and d.z*(u.position.z-center.z)>0.)
            var changes := 0
            for u in alive:
                var axis: Vector3 = u.intent.scan_direction
                if tick>0 and previous[u]!=axis:
                    assert(tick-last.get(u,0)>=10)
                    last[u] = tick
                    changes += 1
                previous[u] = axis
            assert(changes<=1)
            for i in 12: await physics_frame
            if tick<7: continue
            for angle in range(0,360,5):
                var ray := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(angle))
                var seen := alive.any(func(u): return u.in_sight_cone(u.position,u.position+ray))
                if count>=4: assert(seen)
                if seen: covered[angle] = true
        if count>=3: assert(covered.size()==72)
        assert(last.size()==maxi(0,count-2))
        for u in alive:
            assert(u.position.z < -19.)
            u.position.z += 23.65
            u.destination = u.position+Vector3.FORWARD*60.
        if count==6:
            alive[0].movement.path = [alive[0].position+Vector3.RIGHT*5.]
            scan.update(alive,Vector3.ZERO,.2)
            assert(alive.any(func(u): return u.position.x>0. and u.intent.scan_direction==Vector3.RIGHT))
            assert(alive.any(func(u): return u.position.x<0. and u.intent.scan_direction==Vector3.LEFT))
            alive[0].movement.reset()
            alive.pop_back().free()
        alive.pop_back().free()
        print("PASS front, rear and flank watches for ",count)
    quit()
