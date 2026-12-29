extends Node3D

const GameClock = preload("res://core/time/game_clock.gd")
const Phase = GameClock.Phase
const Orders = preload("res://strategy/orders/order_manager.gd")
const Missions = preload("res://strategy/mission_manager.gd")
const Regions = preload("res://strategy/region_manager.gd")
const Roster = preload("res://data/units/roster.gd")
const Layout = preload("res://maps/crossroads.gd")
@export_range(1.0,3600.0) var seconds_per_hour := 60.0
var clock: GameClock
var orders: Orders
var mission := Missions.new()
var board := Regions.new(Layout.new())
var force := preload("res://strategy/deployment/squad_manager.gd").new()
var enemy := preload("res://strategy/tactics/enemy_planner.gd").new()
var tasks := preload("res://strategy/tactics/task_manager.gd").new()
var terrain := preload("res://battle/simulation/cover_tactics.gd").new()
var hud := preload("res://ui/planning/command_panel.gd").new()
var starting_counts := []
var pulse := 0.0
var _previous_pause := false
@onready var arena = $Arena

func profiles(_side: int):
    return Roster.profiles()

func spawn(side: int, index: int) -> Vector3:
    var x := 23.0 - floorf(index/10.0)*2.5
    return Vector3(x if side else -x,0,(index%10-4.5)*2.2)

func set_gate(id: String, open: bool) -> bool:
    if clock.phase == Phase.FINISHED or not board.gates.has(id): return false
    if board.gates[id] == open: return true
    for obj in arena.get_node("Cover").get_children():
        if not obj.has_method("footprint") or obj.gate_id != id: continue
        if not open:
            var half = obj.footprint() + Vector2.ONE*.1
            for u in force.units:
                if u.elevation > 0: continue
                var q = obj.to_local(u.global_position)
                if absf(q.x) < half.x and absf(q.z) < half.y: return false
        obj.set_open(open)
        board.gates[id] = open
        terrain.setup(arena.get_node("Battlefield"),arena.get_node("Cover").get_children())
        hud.refresh()
        return true
    return false

func _ready():
    _previous_pause = get_tree().paused
    clock = GameClock.new(seconds_per_hour)
    mission.capture_region = board.map.OBJECTIVE
    mission.home_region = board.map.HOME
    mission.select(mission.goal)
    clock.set_speed(1)
    terrain.setup(arena.get_node("Battlefield"),arena.get_node("Cover").get_children())
    terrain.regions = board
    force.deploy(arena,terrain,profiles,spawn)
    board.update(force.units,0.0,true)
    orders = Orders.new(force,board,terrain)
    orders.defaults()
    add_child(hud)
    hud.setup(self)
    _phase(Phase.DEPLOYMENT)

func _exit_tree():
    if clock:
        clock.restore()
        get_tree().paused = _previous_pause

func _phase(value: GameClock.Phase):
    clock.phase = value
    get_tree().paused = value != Phase.RUNNING
    hud.refresh()

func set_speed(value: int):
    if clock.set_speed(value): hud.refresh()

func issue(index: int, task: int, zone: int, stance: int = Orders.Order.Stance.STANDARD) -> bool:
    if clock.phase == Phase.FINISHED or not orders.submit(0,index,task,zone,stance): return false
    _apply_edit()
    return true

func cancel(index: int) -> bool:
    if clock.phase == Phase.FINISHED or not orders.cancel(0,index): return false
    _apply_edit()
    return true

func _apply_edit():
    if clock.phase == Phase.RUNNING: orders.commit()
    hud.refresh()

func primary():
    match clock.phase:
        Phase.DEPLOYMENT:
            starting_counts = force.alive.duplicate()
            enemy.plan(force,board,mission,orders)
            orders.commit()
            _phase(Phase.RUNNING)
        Phase.RUNNING:
            _phase(Phase.PAUSED)
        Phase.PAUSED:
            orders.commit()
            _phase(Phase.RUNNING)
        Phase.FINISHED:
            get_tree().reload_current_scene()

func _physics_process(delta):
    if clock.phase != Phase.RUNNING: return
    var on_hour := clock.advance(delta)
    pulse += delta
    if pulse < .25 and not on_hour and 0 not in force.alive: return
    board.update(force.units,pulse)
    # The tick ending exactly on the hour belongs to the preceding interval.
    tasks.tick(force,board,pulse,clock.hours - int(on_hour))
    orders.update(pulse)
    pulse = 0.0
    if mission.check(force.alive,board.owners,clock.hours,on_hour):
        orders.close()
        clock.restore()
        _phase(Phase.FINISHED)
        return
    if on_hour:
        enemy.plan(force,board,mission,orders)
        orders.commit()
    hud.refresh()
