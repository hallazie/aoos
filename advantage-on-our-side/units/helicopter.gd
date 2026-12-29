extends "res://units/tactical_unit.gd"

# Root tracks the ground projection, just like infantry. Only the model flies.
var rotor: Node3D

func _ready():
    elevation = 3.0
    aim_offset = 0.0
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
    hurtbox.collision_layer = Tracer.LAYER_A if team == 0 else Tracer.LAYER_B
    hurtbox.collision_mask = 0
    add_child(hurtbox)
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(1,.85,1.8)
    shape.position.y = 4
    hurtbox.add_child(shape)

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
    var flat := facing.slide(Vector3.UP)
    if not flat.is_zero_approx(): look_at(global_position+flat)
    if _pending:
        _pending = false
        var p := get_aim_point()
        var up := Vector3.RIGHT if absf(facing.y) > .99 else Vector3.UP
        fire_weapon(Transform3D(Basis.looking_at(facing,up),p+facing*.8),p)
