extends SceneTree
## 验证步枪连射节奏、后坐累积和恢复，以及 SWAT 的匍匐、停火与半蹲复射。

const SWAT = preload("res://prefabs/characters/infantry/swat/swat.tscn")
var frames := []
var spreads := []
var poses := []

func _initialize():
    call_deferred("check")

func check():
    var unit = SWAT.instantiate()
    var target = SWAT.instantiate()
    target.team = 1
    target.position.z = -7.
    root.add_child(unit)
    root.add_child(target)
    unit.spawn_projectiles = false
    unit.fired.connect(func(p):
        frames.append(Engine.get_physics_frames())
        spreads.append(unit.extra_spread)
        poses.append(Vector3(unit._prone,unit._kneel,p.origin.y)))
    unit.set_motion(Vector3.ZERO,Vector3.FORWARD)
    unit.trigger_held = true
    for i in 90: await physics_frame
    unit.trigger_held = false
    assert(frames.size()>=12 and spreads.front()==0. and spreads.back()==6.)
    for i in range(1,frames.size()):
        assert(frames[i]-frames[i-1]==6)
        if i<=9: assert(spreads[i]>spreads[i-1])
    var count := frames.size()
    for i in 50: await physics_frame
    assert(unit.extra_spread==0. and frames.size()==count and target.extra_spread==0.)
    print("PASS 0.1s rifle cadence, spread growth, cap and recovery")
    frames.clear()
    poses.clear()
    unit.attack_target(target)
    var prone_frames := 0
    for i in 160:
        await physics_frame
        if unit._prone==1.:
            prone_frames+=1
            assert(unit.get_aim_point().y<.5 and frames.size()==5)
            unit.shoot()
        if frames.size()>=6: break
    print("Shots ",frames," poses ",poses)
    assert(frames.size()==6 and prone_frames>30)
    for i in range(1,5): assert(frames[i]-frames[i-1]==6)
    assert(frames[5]-frames[4]>=89)
    assert(poses[5].x==0. and poses[5].y>.99 and poses[5].z<1.2)
    print("PASS SWAT burst, prone fire lock and kneeling restart")
    frames.clear()
    poses.clear()
    unit.attack_target(null)
    for i in 32: await physics_frame
    unit.configure_battle([unit,target],null,2.15,.1)
    unit.move_to(Vector3(0,0,-5),false)
    var crawl_distance := 0.
    for i in 180:
        await physics_frame
        if unit._prone==1.:
            assert(unit.velocity.length()<.8)
            crawl_distance+=unit.velocity.length()/60.
        if frames.size()>=6: break
    assert(crawl_distance>.2 and poses.size()==6 and poses[5].y>.99)
    print("PASS slow crawl along assigned route and kneeling restart")
    quit()
