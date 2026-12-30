extends Node
## 组装本局战场与管理器，按模拟时间推进地区、任务、小队命令与敌方决策。

const Config = preload("res://scripts/resources/operation_config.gd")
const GameClock = preload("res://core/time/game_clock.gd")
const Orders = preload("res://strategy/orders/order_manager.gd")
const Regions = preload("res://strategy/region_manager.gd")
const Missions = preload("res://strategy/mission_manager.gd")

var arena: Node3D
var orders: Orders
var board: Regions
var mission := Missions.new()
var force := preload("res://strategy/deployment/squad_manager.gd").new()
var enemy := preload("res://strategy/tactics/enemy_planner.gd").new()
var tasks := preload("res://strategy/tactics/task_manager.gd").new()
var terrain := preload("res://scripts/combat/cover_tactics.gd").new()
var pulse := 0.0

func deploy(field: Node3D, config: Config):
    arena = field
    board = Regions.new(config.layout.new())
    mission.capture_region = board.map.OBJECTIVE
    mission.home_region = board.map.HOME
    mission.select(mission.goal)
    terrain.setup(arena.get_node("Battlefield"),arena.get_node("Cover").get_children())
    terrain.regions = board
    force.deploy(arena,terrain,config.profiles)
    board.update(force.units,0.0,true)
    orders = Orders.new(force,board,terrain)
    orders.defaults()

func plan_orders():
    enemy.plan(force,board,mission,orders)
    orders.commit()

func set_gate(id: String, open: bool) -> bool:
    if not board.gates.has(id): return false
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
        return true
    return false

# 仅在有新战况时通知行动层刷新。
func step(clock: GameClock, delta: float) -> bool:
    var on_hour := clock.advance(delta)
    pulse += delta
    if pulse < .25 and not on_hour and 0 not in force.alive: return false
    board.update(force.units,pulse)
    # 跨到整点的最后一段时间仍计入上一小时。
    tasks.tick(force,board,pulse,clock.hours - int(on_hour))
    orders.update(pulse)
    pulse = 0.0
    if mission.check(force.alive,board.owners,clock.hours,on_hour):
        orders.close()
        return true
    if on_hour:
        plan_orders()
    return true
