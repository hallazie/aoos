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

func _ready():
    _previous_pause = get_tree().paused
    clock = GameClock.new(seconds_per_hour)
    clock.set_speed(1)
    terrain.setup(arena.get_node("Battlefield"),arena.get_node("Cover").get_children())
    force.deploy(arena,terrain,Roster.profiles())
    board.update(force.units)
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

func issue(index: int, task: int, zone: int) -> bool:
    if clock.phase == Phase.FINISHED or not orders.submit(0,index,task,zone): return false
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
    board.update(force.units)
    # The tick ending exactly on the hour belongs to the preceding interval.
    tasks.tick(force,board,pulse,clock.hours - int(on_hour))
    orders.update()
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
