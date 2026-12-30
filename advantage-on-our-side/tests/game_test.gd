extends SceneTree
## 验证主入口、暂停输入、重新部署与关卡切换时的状态隔离和时钟恢复。

const Game = preload("res://game.tscn")
const Crossroads = preload("res://battle/operation.tscn")
const Phase = preload("res://core/time/game_clock.gd").Phase

func _initialize():
    call_deferred("check")

func key(code: Key):
    var event := InputEventKey.new()
    event.keycode = code
    event.pressed = true
    root.push_input(event)

func check():
    var initial := [Engine.time_scale,Engine.physics_ticks_per_second,Engine.max_physics_steps_per_frame]
    var game = Game.instantiate()
    root.add_child(game)
    current_scene = game
    var park = game.operation
    assert(park.force.alive == [11,11] and paused)
    assert(park.force.squads[3].title == "守卫1")
    assert(not park.select_mission(-1) and park.select_mission(1))
    assert(park.hud.goal.selected == 1)
    var invalid = park.config.duplicate(true)
    invalid.profiles[0].groups += 1
    assert(not invalid.valid() and park.config.valid())
    var menu = park.pause_menu
    var soldier = park.force.units[0]
    var pose = soldier.arms.current_animation_position
    key(KEY_ESCAPE)
    assert(menu.visible and paused and not park.hud.can_process())
    assert(not park.get_node("BattleCamera").can_process())
    key(KEY_SPACE)
    key(KEY_G)
    key(KEY_4)
    for i in 3: await process_frame
    assert(park.board.gates.G and park.clock.speed == 1 and menu.visible)
    assert(soldier.arms.current_animation_position == pose)
    menu.get_node("%Resume").pressed.emit()
    assert(not menu.visible and paused and park.clock.phase == Phase.DEPLOYMENT)
    var profile = park.config.profiles[0]
    park.force.squads[0].kits = 0
    key(KEY_SPACE)
    assert(not paused and not park.select_mission(0))
    key(KEY_4)
    key(KEY_ESCAPE)
    var elapsed = park.clock.elapsed
    for i in 3: await process_frame
    assert(paused and menu.visible and park.clock.elapsed == elapsed)
    key(KEY_ESCAPE)
    assert(not paused and not menu.visible and park.hud.can_process())
    key(KEY_SPACE)
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    assert(not menu.visible and park.clock.phase == Phase.PAUSED)
    assert(paused and park.clock.speed == 4)
    key(KEY_G)
    assert(not park.board.gates.G)
    key(KEY_SPACE)
    for unit in park.force.units.duplicate():
        if unit.team == 0: unit.take_damage(1000)
    for i in 3: await process_frame
    assert(park.clock.phase == Phase.FINISHED)
    key(KEY_ESCAPE)
    assert(menu.visible)
    key(KEY_ESCAPE)
    assert(paused and park.clock.phase == Phase.FINISHED)
    park.hud.action.pressed.emit()
    await process_frame
    assert(not is_instance_valid(park) and current_scene == game)
    var fresh = game.operation
    assert(fresh.config.profiles[0] == profile and fresh.force.squads[0].kits == 3)
    assert(fresh.board.gates.G and fresh.clock.speed == 1 and fresh.mission.goal == 0)
    assert(fresh.clock.phase == Phase.DEPLOYMENT and paused)
    game.load_operation(Crossroads)
    assert(not is_instance_valid(fresh) and game.operation.force.alive == [25,25])
    assert(game.container.get_child_count() == 1)
    game.free()
    assert(not paused and initial == [Engine.time_scale,Engine.physics_ticks_per_second,Engine.max_physics_steps_per_frame])
    print("PASS game entry, input, redeployment and scene isolation")
    quit()
