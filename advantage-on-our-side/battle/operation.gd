extends Node3D
## 管理单局行动的部署、运行、暂停和结束，校验玩家输入并发布本局状态变化。

signal state_changed
signal gate_blocked(id: String)
signal redeploy_requested

const GameClock = preload("res://core/time/game_clock.gd")
const Phase = GameClock.Phase
const Config = preload("res://scripts/resources/operation_config.gd")
const Runtime = preload("res://scripts/system/runtime_manager.gd")
const Orders = Runtime.Orders

@export var config: Config
@export_range(1.0,3600.0) var seconds_per_hour := 60.0

@onready var runtime: Runtime = $Runtime
@onready var arena = $Arena
@onready var hud = $UI
@onready var pause_menu: CanvasLayer = $PauseMenu

var clock: GameClock
var starting_counts := []
var _previous_pause := false
var board:
    get: return runtime.board
var force:
    get: return runtime.force
var terrain:
    get: return runtime.terrain
var mission:
    get: return runtime.mission
var orders: Orders:
    get: return runtime.orders

func _ready():
    if not config or not config.valid():
        push_error("行动配置缺失或编制与部署点不匹配")
        process_mode = PROCESS_MODE_DISABLED
        return
    _previous_pause = get_tree().paused
    clock = GameClock.new(seconds_per_hour)
    clock.set_speed(1)
    runtime.deploy(arena,config)
    get_tree().process_frame.connect(_preview_idle)
    $BattleCamera.setup($Arena/Battlefield.bounds.grow(5))
    hud.setup(self,$BattleCamera)
    $InputHandler.setup(self)
    $PauseMenu/%Resume.pressed.connect(toggle_pause_menu)
    $PauseMenu/%Quit.pressed.connect(get_tree().quit)
    _phase(Phase.DEPLOYMENT)

# 菜单只冻结场景树，保留原行动阶段和未提交的战术命令。
func toggle_pause_menu():
    var open := not pause_menu.visible
    pause_menu.visible = open
    get_tree().paused = open or clock.phase != Phase.RUNNING
    hud.process_mode = PROCESS_MODE_DISABLED if open else PROCESS_MODE_ALWAYS
    $BattleCamera.set_menu_open(open)
    if open: $PauseMenu/%Resume.grab_focus()

func toggle_gate(id: String):
    if clock.phase == Phase.FINISHED or not board.gates.has(id): return
    if not set_gate(id,not board.gates[id]): gate_blocked.emit(id)

func set_gate(id: String, open: bool) -> bool:
    if clock.phase == Phase.FINISHED or not runtime.set_gate(id,open): return false
    state_changed.emit()
    return true

func select_mission(index: int) -> bool:
    if clock.phase != Phase.DEPLOYMENT or index not in Runtime.Missions.Goal.values(): return false
    mission.select(index)
    state_changed.emit()
    return true

# 部署阶段只推进步兵待机姿态，战术暂停时不再播放。
func _preview_idle():
    if pause_menu.visible: return
    for u in force.units:
        if u.has_method("preview_idle"): u.preview_idle(get_process_delta_time())

func _exit_tree():
    if get_tree().process_frame.is_connected(_preview_idle):
        get_tree().process_frame.disconnect(_preview_idle)
    if clock:
        clock.restore()
        get_tree().paused = _previous_pause

func _phase(value: GameClock.Phase):
    clock.phase = value
    get_tree().paused = value != Phase.RUNNING
    state_changed.emit()

func set_speed(value: int):
    if clock.set_speed(value): state_changed.emit()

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
    state_changed.emit()

func primary():
    match clock.phase:
        Phase.DEPLOYMENT:
            get_tree().process_frame.disconnect(_preview_idle)
            starting_counts = force.alive.duplicate()
            runtime.plan_orders()
            _phase(Phase.RUNNING)
        Phase.RUNNING:
            _phase(Phase.PAUSED)
        Phase.PAUSED:
            orders.commit()
            _phase(Phase.RUNNING)
        Phase.FINISHED:
            redeploy()

func redeploy():
    if get_tree().current_scene == self:
        get_tree().reload_current_scene()
    else:
        redeploy_requested.emit()

func _should_finish() -> bool:
    return mission.result != Runtime.Missions.Result.RUNNING

func _physics_process(delta):
    if clock.phase != Phase.RUNNING or not runtime.step(clock,delta): return
    if _should_finish():
        clock.restore()
        _phase(Phase.FINISHED)
    else:
        state_changed.emit()
