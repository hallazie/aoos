extends "res://scripts/characters/machines/machine_unit.gd"
## 构建直升机模型并驱动旋翼动画，根节点跟踪机体在地面的投影。

# Root tracks the ground projection, just like infantry. Only the model flies.
var rotor: Node3D

func _ready():
    elevation = 3.0
    body_size = Vector3(1,.85,1.8)
    barrel_length = .8
    aim_height = 1.0
    can_capture = false
    super()
    attack_range = 13
    max_health = 135
    health = max_health
    damage = 20
    var tint := Color("a8d760") if team == 0 else Color("ef624b")
    _box(Vector3(0,4,0),Vector3(1,.85,1.65),tint)
    _box(Vector3(0,4,-.68),Vector3(.85,.6,.52),Color("253c49"))
    _box(Vector3(0,4.1,1.45),Vector3(.2,.2,1.55),tint)
    _box(Vector3(0,4.35,2.15),Vector3(.12,.65,.38),tint)
    rotor = _box(Vector3(0,4.55,0),Vector3(3.5,.055,.14),Color("293238"))

func _box(p, size, color):
    var node := MeshInstance3D.new()
    node.mesh = BoxMesh.new()
    node.mesh.size = size
    node.position = p
    node.material_override = StandardMaterial3D.new()
    node.material_override.albedo_color = color
    add_child(node)
    return node

func _process(dt):
    rotor.rotate_y(dt*27)
    super(dt)
