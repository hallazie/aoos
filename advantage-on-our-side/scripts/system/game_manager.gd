extends Node
## 管理主入口与关卡容器，重新部署时只替换行动实例，保留游戏根节点。

@export var initial_operation: PackedScene
@onready var container := $Scene
const Operation = preload("res://battle/operation.gd")
var operation: Operation
var _scene: PackedScene

func _ready():
    load_operation(initial_operation)

func load_operation(scene: PackedScene):
    if not scene or not scene.can_instantiate():
        push_error("请指定可实例化的行动地图")
        return
    var next := scene.instantiate()
    if not next is Operation or not next.config or not next.config.valid():
        push_error("行动场景或编制无效：" + scene.resource_path)
        next.free()
        return
    if operation:
        operation.free()
    _scene = scene
    operation = next
    operation.redeploy_requested.connect(_restart, CONNECT_ONE_SHOT)
    container.add_child(operation)

func _restart():
    _reload_if_current.call_deferred(operation)

func _reload_if_current(previous):
    if is_instance_valid(previous) and previous == operation:
        load_operation(_scene)
