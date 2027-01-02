extends SceneTree
## 在清剿实景检查救护、待命、暂停、中断、消耗和拾取，不依赖随机战斗结果。

func _initialize():
    call_deferred("check")

func check():
    seed(451)
    var game = preload("res://demos/sweep.tscn").instantiate()
    root.add_child(game)
    await process_frame
    var squad = game.force.squads[0]
    var brain = squad.brain
    var medic = brain.medic
    var patient = squad.members[0]
    assert(medic.kits==5 and brain.kits.size()==5)
    for kit in brain.kits: assert(not kit.visible and game.terrain.clear(kit.position))
    game.primary()
    for unit in game.force.units.duplicate():
        if unit.team==1: unit.take_damage(unit.health)
    patient.health = 75
    assert(not medic.rescue(squad.survivors(),game.terrain,true,.2))
    patient.cover_state = "hide"
    assert(medic.rescue(squad.survivors(),game.terrain,true,.2))
    patient.release_cover()
    medic.cancel()
    var start = squad.members[1].position
    for i in 240:
        await physics_frame
        if medic.elapsed>.3: break
    assert(medic.patient==patient and medic.elapsed>.3)
    assert(patient.intent.aid==medic.Intent.Aid.RECEIVE and not medic.mounted_weapon.visible)
    var held = squad.members[1].position
    var time = medic.elapsed
    game.primary()
    for i in 30: await process_frame
    assert(medic.elapsed==time and medic.kits==5)
    game.primary()
    for i in 15: await physics_frame
    assert(squad.members[1].position==held)
    patient.take_damage(5)
    for i in 15: await physics_frame
    assert(medic.patient==null and medic.kits==5 and patient.health==70)
    for i in 540:
        await physics_frame
        if medic.kits==4: break
    assert(patient.health==200 and medic.kits==4)
    assert(squad.members[1].position!=start)
    await process_frame
    assert(medic.mounted_weapon.visible and patient.mounted_weapon.visible)
    for unit in [medic,patient]:
        for side in ["L","R"]:
            var hand = unit.skeleton.find_bone("Hand"+side)
            assert(unit.skeleton.get_bone_pose_position(hand).is_zero_approx())
    medic.health = 120
    for i in 210: await physics_frame
    assert(medic.health==200 and medic.kits==3)
    medic.kits = 0
    patient.health = 100
    for i in 30: await physics_frame
    assert(medic.patient==null and patient.health==100)
    var kit = brain.kits[0]
    patient.position = kit.position+Vector3.FORWARD*4.
    brain._collect([patient],game.terrain)
    assert(kit.visible and medic.kits==0)
    patient.position = kit.position
    brain._collect([patient],game.terrain)
    brain._collect([patient],game.terrain)
    assert(medic.kits==1 and brain.kits.size()==4)
    medic.take_damage(200)
    for i in 20: await physics_frame
    assert(brain.state==brain.State.MOVING)
    print("PASS medic cover, approach, pause, interruption, healing, self-aid, pickup, depletion and death")
    game.free()
    quit()
