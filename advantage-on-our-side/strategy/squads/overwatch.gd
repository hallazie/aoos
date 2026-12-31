extends RefCounted
## 组织 SWAT 行军跟随与接敌跃进。每段落点只分配一次，到位的队员先转为掩护，再交接下一组。

const Intent = preload("res://strategy/squads/member_intent.gd")
const Role = Intent.Role
var contact
var moving := {}
var support := []
var handoffs := 0

func reset():
    contact = null
    moving.clear()
    support.clear()
    handoffs = 0

# 在路线拐角收拢队形，跟随队长所在的通道，避免横向偏移落进建筑。
func follow(leader, alive: Array, goal: Vector3, terrain):
    var forward: Vector3 = (goal-leader.position).normalized()
    if not leader.movement.path.is_empty():
        forward = leader.position.direction_to(leader.movement.path.front())
    var lateral := forward.cross(Vector3.UP)
    var wait := false
    for i in range(1,alive.size()):
        var u = alive[i]
        var row := ceili(i*.5)
        var offset := lateral*(1. if i%2 else -1.) - forward*(1.1*row)
        var point: Vector3 = leader.position+offset
        if not terrain.clear(point) or not terrain.walkable(leader.position,point):
            point = leader.position
        if u.position.distance_to(leader.position)>6.: wait = true
        if u.position.distance_to(point)<.55:
            u.apply_intent(Intent.new(Role.HOLD))
        else:
            u.apply_intent(Intent.new(Role.FOLLOW,null,false,point))
    var next := goal if not leader.destination.is_equal_approx(goal) else Vector3.INF
    leader.apply_intent(Intent.new(Role.HOLD if wait else Role.ADVANCE,null,false,next))

func choose(memory):
    if is_instance_valid(contact) and contact in memory.contacts: return contact
    var closest = null
    var best := INF
    for enemy in memory.contacts:
        var distance: float = memory.center.distance_squared_to(enemy.position)
        if distance < best:
            best = distance
            closest = enemy
    return closest

func engage(alive: Array, enemy, terrain, targets: Dictionary):
    if not is_instance_valid(contact) or contact!=enemy:
        reset()
        contact = enemy
        for i in alive.size():
            var u = alive[i]
            if i%2==1 or alive.size()==1:
                _advance(u,terrain)
            else:
                support.append(u)
                _cover(u,terrain,true)
    for u in moving.keys():
        if u.dead:
            moving.erase(u)
            continue
        var slot = terrain.assignments.get(u)
        var ready: bool = slot!=null and slot.phase!="approach"
        if slot==null:
            ready = u.position.distance_to(moving[u])<.6 or (targets.has(u) and u.can_attack_from(u.position,targets[u]))
        if ready:
            moving.erase(u)
            _cover(u,terrain,false)
    for u in alive:
        if not moving.has(u):
            var slot = terrain.assignments.get(u)
            u.apply_intent(Intent.new(Role.COVER,targets.get(u,enemy),slot!=null))
    if not moving.is_empty(): return
    # 等待现有掩护组落位；已能射击的成员继续压制，缺员时由幸存者补位。
    var next := []
    for u in alive:
        var slot = terrain.assignments.get(u)
        if slot!=null and slot.phase=="approach": return
        var firing_point: Vector3 = slot.peek if slot!=null else u.position
        if not targets.has(u) or not u.can_attack_from(firing_point,targets[u]):
            next.append(u)
    if next.is_empty(): return
    var group := next.filter(func(u): return u in support)
    if group.is_empty(): group = next
    group.resize(mini(group.size(),ceili(alive.size()*.5)))
    support = alive.filter(func(u): return u not in group)
    handoffs += 1
    for u in group: _advance(u,terrain)

func _cover(u,terrain,seek: bool):
    if seek and not terrain.assignments.has(u):
        var slot = terrain.overwatch_slot(u,contact,false)
        if slot!=null: u.occupy_cover(slot)
    u.apply_intent(Intent.new(Role.COVER,contact,terrain.assignments.has(u)))

func _advance(u,terrain):
    var slot = terrain.overwatch_slot(u,contact,true)
    if slot!=null:
        u.occupy_cover(slot)
        moving[u] = slot.origin
        u.apply_intent(Intent.new(Role.ADVANCE,contact,true,slot.origin))
        return
    # 无法直达更近的掩体时只沿可走路径前进一段，下一组到位后再选点。
    var route: Array = terrain.route(u.position,contact.position)
    var goal: Vector3 = u.position
    if not route.is_empty(): goal = goal.move_toward(route.front(),4.)
    moving[u] = goal
    u.apply_intent(Intent.new(Role.ADVANCE,contact,false,goal))
