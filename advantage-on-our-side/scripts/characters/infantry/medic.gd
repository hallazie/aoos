extends "res://scripts/characters/infantry/rifleman/rifleman.gd"
## 管理随身急救包和单次救护进度，移动、战斗与受伤动作沿用 SWAT。

const DURATION := 3.
const REACH := .94
var kits := 5
var patient
var elapsed := 0.
var travel := 0.
var retry := 0.

func cancel():
    patient = null
    elapsed = 0.
    travel = 0.

func _safe(unit, engaged: bool) -> bool:
    return not unit.dead and unit.health<unit.max_health and unit.hit_pause<=0. and (
        not engaged or unit.cover_state=="hide")

func _hold(unit, mode: Intent.Aid, other):
    var next := Intent.new(Intent.Role.HOLD,null,unit.cover_state=="hide")
    next.aid = mode
    next.scan_direction = unit.position.direction_to(other.position)
    unit.apply_intent(next)

# 清剿队按健康比例降序排列。锁定后不因队长或伤情排序变化而换人。
func rescue(alive: Array, terrain, engaged: bool, delta: float) -> bool:
    retry = maxf(0.,retry-delta)
    if dead or kits<=0 or hit_pause>0. or retry>0.:
        cancel()
        return false
    if patient!=null and not _safe(patient,engaged):
        cancel()
        return false
    if patient==null:
        for i in range(alive.size()-1,-1,-1):
            var candidate = alive[i]
            if not _safe(candidate,engaged): continue
            if candidate!=self and terrain.route(position,candidate.position).is_empty(): continue
            patient = candidate
            break
    if patient==null: return false
    var close: bool = patient==self or (position.distance_to(patient.position)<=REACH and terrain.walkable(position,patient.position))
    if not close:
        travel += delta
        if travel>10. or (travel>delta and path_blocked):
            retry = 3.
            cancel()
            return false
        _hold(patient,Intent.Aid.WAIT,self)
        apply_intent(Intent.new(Intent.Role.FOLLOW,null,false,patient.position))
    else:
        if intent and intent.aid in [Intent.Aid.TREAT,Intent.Aid.SELF]: elapsed += delta
        if elapsed>=DURATION:
            kits -= 1
            patient.heal(patient.max_health)
            cancel()
            return false
        if patient==self:
            _hold(self,Intent.Aid.SELF,self)
        else:
            _hold(self,Intent.Aid.TREAT,patient)
            _hold(patient,Intent.Aid.RECEIVE,self)
    for member in alive:
        if member!=self and member!=patient:
            member.apply_intent(Intent.new(Intent.Role.HOLD,null,member.cover_state=="hide"))
    return true
