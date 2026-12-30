extends RefCounted
## 根据任务目标和战场状态为敌方小队规划行动命令。

const Task = preload("res://strategy/orders/squad_order.gd").Task
const Mission = preload("res://strategy/mission_manager.gd")

func plan(force, board, mission, orders):
    var target: int = mission.target
    if mission.goal == Mission.Goal.ELIMINATE:
        var counts := {}
        for unit in force.units:
            if unit.team != 0: continue
            var zone = board.at(unit.position)
            if zone < 0: continue
            counts[zone] = counts.get(zone,0)+1
            if counts[zone] > counts.get(target,0): target = zone
    for index in force.squads.size():
        var squad = force.squads[index]
        if squad.team != 1: continue
        if squad.order.task in [Task.GATHER,Task.RECON]: continue
        var kind := Task.GUARD if board.owners[target] == 1 else Task.ASSAULT
        if squad.order.task == Task.SUPPORT: kind = Task.SUPPORT
        orders.submit(1, index, kind, target)
