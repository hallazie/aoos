extends RefCounted
## 维护行动阶段和时间倍率，按模拟时间累计游戏小时并生成时钟显示文本。

enum Phase { DEPLOYMENT, RUNNING, PAUSED, FINISHED }
const SPEEDS = [1, 2, 4]

var phase := Phase.DEPLOYMENT
var speed := 1
var elapsed := 0.0
var hours := 0
var seconds_per_hour: float
var _original_scale: float
var _original_ticks: int
var _original_steps: int

func _init(duration: float):
    seconds_per_hour = maxf(1.0, duration)
    _original_scale = Engine.time_scale
    _original_ticks = Engine.physics_ticks_per_second
    _original_steps = Engine.max_physics_steps_per_frame

func set_speed(value: int) -> bool:
    if value not in SPEEDS or phase == Phase.FINISHED: return false
    speed = value
    # Godot scales delta. Increase tick frequency too to keep each simulation
    # step the same size for ballistics, cooldowns and Jolt.
    Engine.physics_ticks_per_second = _original_ticks * speed
    Engine.max_physics_steps_per_frame = _original_steps * speed
    Engine.time_scale = speed
    return true

func restore():
    Engine.time_scale = _original_scale
    Engine.physics_ticks_per_second = _original_ticks
    Engine.max_physics_steps_per_frame = _original_steps

func advance(delta: float) -> bool:
    if phase != Phase.RUNNING: return false
    elapsed += delta
    var reached := floori((elapsed + 0.000001) / seconds_per_hour)
    if reached <= hours: return false
    hours = reached
    return true

func display() -> String:
    var minutes := floori((elapsed + 0.000001) * 60.0 / seconds_per_hour)
    return "%02d:%02d" % [minutes / 60, minutes % 60]
