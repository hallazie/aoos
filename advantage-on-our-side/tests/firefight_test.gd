extends SceneTree
## 在空场和实车掩体旁验证火力比较、连射和间歇侧移、劣势隐蔽与侧翼射击点。

const SWAT = preload("res://prefabs/characters/infantry/swat/swat.tscn")
const Fight = preload("res://strategy/squads/firefight.gd")
var terrain = preload("res://scripts/combat/cover_tactics.gd").new()
var units := []
var shots := 0

func _initialize():
    call_deferred("check")

func add_unit(point: Vector3,team: int):
    var u = SWAT.instantiate()
    u.position = point
    u.team = team
    u.spawn_projectiles = false
    root.add_child(u)
    units.append(u)
    u.configure_battle(units,terrain,2.15,.1)
    if team==0: u.move_to(point,false)
    return u

func check():
    var field = preload("res://scripts/environment/battlefield.gd").new()
    var arena := Node3D.new()
    root.add_child(arena)
    arena.add_child(field)
    field.bounds = Rect2(-25,-20,50,40)
    terrain.setup(field,[])
    var a = add_unit(Vector3.ZERO,0)
    var b = add_unit(Vector3(3,0,0),0)
    var c = add_unit(Vector3(-3,0,5),0)
    var enemy = add_unit(Vector3(0,0,-8),1)
    var alive := [a,b,c]
    a.fired.connect(func(_pose): shots+=1)
    for i in 5: await physics_frame
    assert(Fight.plan(alive,[enemy],terrain,{}))
    assert(a.intent.pace and b.intent.pace and c.intent.flanking)
    var flank: Vector3 = c.intent.waypoint
    assert(absf(flank.x)>2. and c.can_attack_from(flank,enemy))
    var left := false
    var right := false
    var rest := false
    var burst := false
    for i in 310:
        await physics_frame
        if i%6==0: Fight.plan(alive,[enemy],terrain,{})
        assert(a._prone==0. and a.position.length()<.61)
        left = left or a.position.x<-.25
        right = right or a.position.x>.25
        if a.velocity.length()>.1:
            if a.burst_rest>0.: rest = true
            elif shots>0: burst = true
    assert(left and right and burst and rest and shots>=10)
    assert(c.position.distance_to(flank)<.9 and not c.intent.flanking)
    print("PASS sustained fire, lateral steps during bursts and gaps, reachable flank")
    enemy.damage = 200
    var prone := false
    for i in 160:
        await physics_frame
        if i%6==0: Fight.plan(alive,[enemy],terrain,{})
        if a._prone==1.: prone = true
    assert(not a.intent.pace and prone)
    print("PASS outgunned shooters go prone")
    var car = preload("res://prefabs/vehicles/hatchback/hatchback.tscn").instantiate()
    root.add_child(car)
    terrain.setup(field,[car])
    a.position = Vector3(-3,0,-1.47)
    b.position = Vector3(-3,0,-4)
    enemy.position = Vector3(4,0,-2.59)
    # 换场后重新面向汽车另一侧的敌人，避免继承上次交火的朝向。
    for u in [a,b]:
        u.move_to(u.position,false)
        u.set_motion(Vector3.ZERO,enemy.position-u.position)
        u.preview_idle(.6)
    for i in 15: await physics_frame
    assert(Fight.plan([a,b],[enemy],terrain,{}))
    var slot = terrain.assignments.get(a)
    assert(slot!=null and terrain.firing_slot(a,slot,enemy))
    assert(not a.intent.flanking and not a.intent.pace and a.intent.seek_cover)
    print("PASS attack-capable cover before exposed fire or flank")
    quit()
