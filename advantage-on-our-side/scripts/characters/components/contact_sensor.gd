extends RefCounted
## 筛选单位可见的敌人，结合优先目标和射界选择攻击对象。

var visible := []

func choose(unit: Node3D, candidates: Array, slot, priority: Node3D):
    visible.clear()
    var radius_sq: float = unit.sight_range*unit.sight_range
    var best:=INF
    var selected=null
    var stationed: bool=slot!=null and slot.phase!="approach"
    var watch: Vector3=slot.origin if stationed else unit.position
    for other in candidates:
        if other.team==unit.team or other.dead or other==priority: continue
        var dist:=watch.distance_squared_to(other.position)
        if dist>radius_sq or not unit.in_sight_cone(watch,other.position): continue
        # Check the peek point too so the soldier's own cover doesn't
        # cause a lost contact on every return to the hidden pose.
        var seen: bool = unit.clear_shot(watch+Vector3.UP*(unit.elevation+unit.eye_height),other.get_aim_point())
        if not seen and stationed:
            seen=unit.clear_shot(slot.peek+Vector3.UP*(unit.elevation+unit.eye_height),other.get_aim_point())
        if not seen: continue
        visible.append(other)
        if stationed and not unit.can_attack_from(slot.peek,other): dist+=radius_sq
        if dist<best:
            best=dist
            selected=other
    return selected
