extends "res://scripts/system/runtime_manager.gd"
## 配置清剿专用编制和生命值，守卫原地警戒，任一方全灭后结束。

const SweepBrain = preload("res://maps/sweep/sweep_brain.gd")
const Order = Orders.Order

# 两方从当前位置开始执行，巡逻路点由清剿组逐次决定，不先派往地区中心。
class Roster extends "res://strategy/deployment/squad_manager.gd":
    func dispatch(squad, board, terrain) -> bool:
        if squad.order.task not in [Task.SWEEP,Task.GUARD]:
            return super.dispatch(squad,board,terrain)
        for u in squad.survivors():
            u.move_to(u.position,false)
        squad.brain.begin(squad)
        if squad.order.task == Task.SWEEP:
            squad.brain.search(terrain)
        return true

class Sentry extends "res://strategy/squads/squad_brain.gd":
    func begin(squad):
        super.begin(squad)
        state = State.DEFENDING
        for u in squad.survivors():
            u.apply_intent(Intent.new(Role.HOLD))

    func tick(_squad, alive: Array, _board, _terrain, _delta: float):
        memory.observe(alive)
        state = State.ENGAGING if memory.nearby_threats else State.DEFENDING

func deploy(field: Node3D, config: Config):
    force = Roster.new()
    super.deploy(field,config)
    mission.select(Missions.Goal.ELIMINATE)
    var team = force.squads[0]
    team.brain = SweepBrain.new()
    force.squads[1].brain = Sentry.new()
    for u in force.units:
        u.max_health = u.max_health*2 if u.team==0 else u.max_health/2
        u.health = u.max_health
    for i in board.map.POSTS.size():
        var guard = force.squads[1].members[i]
        guard.position = board.map.POSTS[i]
        assert(terrain.clear(guard.position), "守卫哨位被占用")
    orders.submit(0,0,Order.Task.SWEEP,0,Order.Stance.AGGRESSIVE)
    orders.submit(1,1,Order.Task.GUARD,0)

func plan_orders():
    orders.commit()

func step(clock: GameClock, delta: float) -> bool:
    clock.advance(delta)
    pulse += delta
    if pulse < .20 and 0 not in force.alive: return false
    if mission.check(force.alive,board.owners,clock.hours,false):
        for squad in force.squads:
            var won = force.alive[squad.team] > 0
            squad.order.finish(Order.Status.COMPLETED if won else Order.Status.FAILED,"清剿结束")
        orders.close()
    else:
        orders.update(pulse)
    pulse = 0.
    return true
