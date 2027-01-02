extends RefCounted
## 根据小队共享的目视接触比较有效火力，为每人选择射击掩体、原地交火或侧翼路线。

const Intent = preload("res://strategy/squads/member_intent.gd")
const Role = Intent.Role

# 只统计有射界的单位，每名射手只计一次。暂时收回掩体和连射间隙不改变火力判断。
static func power(u) -> float:
    return u.damage*u.fire_rate/maxf(.01,u._interval)

static func _target(u,enemies: Array,preferred,terrain):
    var slot = terrain.assignments.get(u)
    var best = null
    for enemy in enemies:
        if not is_instance_valid(enemy) or enemy.dead: continue
        var exposed: bool = enemy in u.sensor.visible and u.can_attack_from(u.position,enemy)
        if not exposed and (slot==null or slot.phase=="approach" or not terrain.firing_slot(u,slot,enemy)): continue
        if enemy==preferred: return enemy
        if best==null: best = enemy
    return best

static func _flank(u,enemy,front: Vector3,terrain,reserved: Array) -> Vector3:
    var axis: Vector3 = enemy.position.direction_to(front)
    if axis.is_zero_approx(): axis = Vector3.BACK
    var side := axis.cross(Vector3.UP)
    if side.dot(u.position-front)<0.: side = -side
    var best := Vector3.INF
    var cost := INF
    for angle in [45.,70.,100.]:
        var radians := deg_to_rad(angle)
        for sign_x in [1.,-1.]:
            var radial: Vector3 = axis*cos(radians)+side*sign_x*sin(radians)
            for scale in [.78,.52]:
                var point: Vector3 = enemy.position+radial*u.attack_range*scale
                if not terrain.clear(point) or not u.can_attack_from(point,enemy): continue
                if reserved.any(func(p): return p.distance_to(point)<1.5): continue
                var length := 0.
                var start: Vector3 = u.position
                if start.distance_to(point)>=cost: continue
                var route: Array = terrain.route(start,point)
                if route.is_empty(): continue
                for corner in route:
                    length += start.distance_to(corner)
                    start = corner
                if length<cost:
                    cost = length
                    best = point
    return best

static func plan(alive: Array,enemies: Array,terrain,targets: Dictionary,hold_all := true,cover_unit = null) -> bool:
    var shooters := {}
    var ours := 0.
    var theirs := 0.
    var front := Vector3.ZERO
    for u in alive:
        var target = _target(u,enemies,targets.get(u),terrain)
        if target==null: continue
        shooters[u] = target
        front += u.position
        ours += power(u)
    if shooters.is_empty(): return false
    front /= shooters.size()
    for enemy in enemies:
        if not is_instance_valid(enemy) or enemy.dead: continue
        if alive.any(func(u): return enemy.can_attack_from(enemy.position,u)):
            theirs += power(enemy)

    var primary = shooters.values().front()
    var occupied := {}
    var reserved := []
    var covered := {}
    # 保留仍能射击的掩位，避免每次决策把探身动画重置到进场阶段。
    for u in alive:
        var slot = terrain.assignments.get(u)
        if slot==null: continue
        for enemy in enemies:
            if terrain.firing_slot(u,slot,enemy):
                covered[u] = enemy
                occupied[slot.source] = true
                reserved.append(slot.peek)
                break
        if not covered.has(u): u.release_cover()
    for u in alive:
        var target = shooters.get(u,primary)
        if not covered.has(u):
            var candidates := [target]
            for enemy in enemies:
                if enemy!=target: candidates.append(enemy)
            for enemy in candidates:
                if u.seek_firing_cover(enemy,occupied):
                    covered[u] = enemy
                    occupied[u._slot.source] = true
                    reserved.append(u._slot.peek)
                    break
        var role := Role.COVER if hold_all or u==cover_unit else Role.ADVANCE
        var previous = u.intent
        var continuing: bool = previous and previous.flanking and previous.focus in enemies and not u.path_blocked \
                and u.position.distance_to(previous.waypoint)>.2 and terrain.clear(previous.waypoint) \
                and u.can_attack_from(previous.waypoint,previous.focus)
        if continuing: target = previous.focus
        var order := Intent.new(role,covered.get(u,target),covered.has(u))
        if not covered.has(u):
            # 途中获得正面射界也要完成侧移，避免刚进射程就停在同一条枪线上。
            if continuing:
                order.flanking = true
                order.waypoint = previous.waypoint
                reserved.append(order.waypoint)
            elif shooters.has(u):
                order.pace = ours>theirs
                order.hold_fire_position = true
                reserved.append(u.position)
            else:
                var point := _flank(u,target,front,terrain,reserved)
                if point.is_finite():
                    order.waypoint = point
                    order.flanking = true
                    reserved.append(point)
                else:
                    order.waypoint = shooters.keys().front().position
        u.apply_intent(order)
    return true
