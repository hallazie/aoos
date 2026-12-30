extends RefCounted
## 定期结算小队任务效果，处理物资采集、友军支援和医疗消耗。

const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task

# Tactical effects run at a lower frequency than movement and ballistics.
func tick(force, board, delta: float, hour: int):
    for u in force.units:
        u.fire_rate = 1.0
        u.supported = false
    for squad in force.squads:
        squad.cooldown = maxf(0.0,squad.cooldown-delta)
        var order = squad.order
        if order.status != Order.Status.EXECUTING: continue
        var zone = order.region
        var side = squad.team
        var present = squad.survivors().filter(func(u): return board.at(u.position) == zone)
        if present.is_empty(): continue
        match order.task:
            Task.RECON:
                var contacts := 0
                for u in force.units:
                    if u.team != side and board.at(u.position) == zone: contacts += 1
                board.intel[side][zone] = contacts
            Task.GATHER:
                if squad.collected_hour == hour or board.stock[zone] == 0 or board.owners[zone] != side: continue
                var amount := mini(board.stock[zone],2 if squad.profile.skill == "supply" else 1)
                board.stock[zone] -= amount
                force.supplies[side] += amount
                squad.collected_hour = hour
                order.collected += amount
            Task.SUPPORT:
                for ally in force.units:
                    if ally.team != side or ally in squad.members: continue
                    if not present.any(func(u): return u.position.distance_to(ally.position) <= 6): continue
                    ally.supported = true
                    ally.fire_rate = 1.25
                    if squad.profile.skill == "medic" and squad.cooldown <= 0 and ally.organic and ally.health < ally.max_health:
                        if squad.kits == 0 and force.supplies[side] > 0:
                            force.supplies[side] -= 1
                            squad.kits += 1
                        if squad.kits > 0:
                            squad.kits -= 1
                            ally.heal(35)
                            squad.cooldown = 3.0
