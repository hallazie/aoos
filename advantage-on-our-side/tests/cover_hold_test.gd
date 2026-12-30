extends SceneTree
## 验证单位在掩体内的最低驻守时间，以及敌人持续在场时的驻守行为。

const FRONT=preload("res://demos/frontline.tscn")
const CAR=preload("res://prefabs/vehicles/hatchback/hatchback.tscn")
var shots=0

func _initialize():
    call_deferred("check")

func check():
    seed(117)
    for persistent in [false,true]:
        var field=FRONT.instantiate()
        field.team_limit=1
        for obj in field.get_node("Cover").get_children(): obj.free()
        field.get_node("Cover").add_child(CAR.instantiate())
        root.add_child(field)
        var unit=field.troops[0]
        var enemy=field.troops[1]
        enemy.attack_target(null)
        unit.damage=1
        unit.fired.connect(func(_pose): shots+=1)
        unit.position=Vector3(-4.,0,1.48)
        enemy.position=Vector3(9.5,0,1.48)
        unit.attack_range=8.
        assert(unit.sight_range==12.)
        for i in 10: await process_frame
        assert(unit.opponent==null and unit.cover_state=="open")
        unit.attack_range=10.
        assert(unit.sight_range==15.)
        for i in 15: await process_frame
        assert(unit.opponent==enemy and unit.cover_state=="approach")
        for i in 120:
            await process_frame
            if unit.cover_state=="hide": break
        var slot=field.cover.assignments[unit]
        var hold=slot.hold_remaining
        assert(slot.low and hold>=8. and hold<=10.)
        if not persistent: enemy.position.x=20.
        for i in 475:
            await process_frame
            assert(unit.cover_state=="hide" and slot.user==unit)
        assert(shots==0)
        for i in 165: await process_frame
        if persistent:
            assert(unit.cover_state=="hide" and slot.user==unit and shots==0)
            enemy.position.x=6.
            for i in 120: await process_frame
            assert(shots>0 and slot.user==unit)
            enemy.position.x=20.
            for i in 45: await process_frame
        assert(unit.cover_state=="open" and slot.user==null)
        assert(unit.objective==field.objectives[1] and unit.velocity.length()>0.)
        print("PASS cover hold ",hold,"s, enemy persisted: ",persistent)
        field.free()
    quit()
