extends RefCounted
## 记录一条小队命令的任务、目标和执行状态，提供有效性查询并记录结束原因。

enum Task { ASSAULT, GUARD, RECON, GATHER, SUPPORT, MOVE, WITHDRAW, REGROUP, SWEEP }
enum Stance { CAUTIOUS, STANDARD, AGGRESSIVE }
const STANCES = ["谨慎", "标准", "激进"]
enum Status { PENDING, EXECUTING, COMPLETED, FAILED, CANCELLED, BLOCKED }
const TASKS = ["夺取", "驻守", "侦察", "采集", "支援", "前往", "撤退", "集结", "清剿"]
const STATES = ["待执行", "执行中", "已完成", "失败", "已取消","通路受阻"]

var id: int
var issuer: int
var squad_id: int
var task: Task
var region: int
var stance: Stance
var status := Status.PENDING
var collected := 0
var blocked_revision := -1
var reason := ""

func _init(serial: int, side: int, index: int, kind: Task, zone: int, policy: Stance = Stance.STANDARD):
    stance = policy
    id = serial
    issuer = side
    squad_id = index
    task = kind
    region = zone

func active() -> bool:
    return status in [Status.PENDING, Status.EXECUTING, Status.BLOCKED]

func finish(result: Status, detail: String):
    if not active(): return
    status = result
    reason = detail
