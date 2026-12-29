extends RefCounted

enum Task { ASSAULT, GUARD, RECON, GATHER, SUPPORT, MOVE, WITHDRAW }
enum Status { PENDING, EXECUTING, COMPLETED, FAILED, CANCELLED }
const TASKS = ["强攻", "驻守", "侦察", "采集", "支援", "前往", "撤退"]
const STATES = ["待执行", "执行中", "已完成", "失败", "已取消"]

var id: int
var issuer: int
var squad_id: int
var task: Task
var region: int
var status := Status.PENDING
var collected := 0
var reason := ""

func _init(serial: int, side: int, index: int, kind: Task, zone: int):
    id = serial
    issuer = side
    squad_id = index
    task = kind
    region = zone

func active() -> bool:
    return status in [Status.PENDING, Status.EXECUTING]

func finish(result: Status, detail: String):
    if not active(): return
    status = result
    reason = detail
