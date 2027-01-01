extends "res://scripts/system/runtime_manager.gd"
## 配置清剿编制、哨兵与巡逻队，胜利后让幸存者继续搜索。

const SweepBrain = preload("res://maps/sweep/sweep_brain.gd")
const Order = Orders.Order

# 双方从当前位置开始执行，不先派往地区中心。
class Roster extends "res://strategy/deployment/squad_manager.gd":
    func deploy(arena, terrain, profiles: Array[Squad.Profile]):
        super.deploy(arena,terrain,profiles)
        var patrols = terrain.regions.map.PATROLS
        for i in patrols.size():
            var plan = patrols[i]
            var spec: Squad.Profile = profiles[0].duplicate()
            spec.size = plan.size
            spec.enemy_title = "巡逻队"
            var squad := Squad.new(1,spec,i)
            squad.brain = Patrol.new(plan.route)
            squads.append(squad)
            for k in spec.size:
                var point: Vector3 = plan.route[0]+Vector3.RIGHT*1.3*k
                assert(terrain.clear(point),"巡逻队出生点被占用")
                _add_member(arena,terrain,squad,point)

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

class Patrol extends "res://strategy/squads/squad_brain.gd":
    var route: Array
    var next := 1

    func _init(points: Array):
        route = points

    func tick(squad, alive: Array, _board, terrain, _delta: float):
        memory.observe(alive)
        var leader = squad.leader
        var enemy = overwatch.choose(memory,leader)
        if enemy != null:
            state = State.ENGAGING
            overwatch.engage(alive,enemy,terrain,memory.assign_targets(alive))
            return
        if state == State.ENGAGING: overwatch.reset()
        state = State.MOVING
        if leader.position.distance_to(route[next]) < .8:
            next = (next+1)%route.size()
        overwatch.follow(leader,alive,route[next],terrain)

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
    for i in range(1,force.squads.size()):
        orders.submit(1,i,Order.Task.GUARD,0)

func plan_orders():
    orders.commit()

func step(clock: GameClock, delta: float) -> bool:
    clock.advance(delta)
    pulse += delta
    var cleared := mission.result == Missions.Result.WON
    if pulse < .20 and (cleared or 0 not in force.alive): return false
    if cleared:
        # 清剿命令已经完成，继续沿用本轮搜索记录。
        var team = force.squads[0]
        if team.leader != null:
            team.brain.tick(team,team.survivors(),board,terrain,pulse)
    elif mission.check(force.alive,board.owners,clock.hours,false):
        for squad in force.squads:
            var won = force.alive[squad.team] > 0
            squad.order.finish(Order.Status.COMPLETED if won else Order.Status.FAILED,"清剿结束")
        orders.close()
    else:
        orders.update(pulse)
    pulse = 0.
    return true
