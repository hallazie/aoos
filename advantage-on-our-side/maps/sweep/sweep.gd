extends "res://battle/operation.gd"
## 作为独立场景入口组装清剿演练，部署、行动、暂停和结算沿用 Operation。

func _should_finish() -> bool:
    return mission.result in [Runtime.Missions.Result.LOST,Runtime.Missions.Result.DRAW]

func _enter_tree():
    if has_node("Arena"): return
    config = Config.new()
    config.layout = preload("res://maps/sweep/layout.gd")
    var team := Config.Profile.new()
    team.size = 6
    team.title = "清剿组"
    team.enemy_title = "守卫"
    team.unit_scene = preload("res://prefabs/characters/infantry/swat/swat.tscn")
    team.enemy_scene = preload("res://prefabs/characters/infantry/swat/swat_red.tscn")
    config.profiles.append(team)
    _add(preload("res://maps/sweep/runtime.gd").new(),"Runtime")
    _add(preload("res://scripts/system/input_handler.gd").new(),"InputHandler")
    _add(preload("res://maps/sweep/hud.gd").new(),"UI")
    var camera := preload("res://scripts/system/battle_camera.gd").new()
    camera.process_mode = PROCESS_MODE_ALWAYS
    camera.fov = 38
    camera.overview_pitch = 56
    camera.environment = Environment.new()
    camera.environment.background_mode = Environment.BG_COLOR
    camera.environment.background_color = Color("98d5e8")
    camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    camera.environment.ambient_light_color = Color("d9e4ff")
    camera.environment.ambient_light_energy = .57
    _add(camera,"BattleCamera")
    _add(preload("res://ui/pause_menu.tscn").instantiate(),"PauseMenu")
    _add(preload("res://maps/sweep/yard.gd").new(),"Arena")

func _add(node: Node, label: String):
    node.name = label
    add_child(node)
