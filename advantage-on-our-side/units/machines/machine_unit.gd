extends "res://units/tactical_unit.gd"
## Simulate on XZ. Altitude offsets both collision and weapon origin.
@export var body_size := Vector3(.65,.5,1.1)
@export var barrel_length := .55

func _ready():
    super()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = body_size
    shape.position.y = elevation + aim_height
    hurtbox.add_child(shape)

func _process(_dt):
    var flat := facing.slide(Vector3.UP)
    if not flat.is_zero_approx(): look_at(global_position+flat)
    if _pending:
        _pending = false
        var p := get_aim_point()
        var up := Vector3.RIGHT if absf(facing.y) > .99 else Vector3.UP
        fire_weapon(Transform3D(Basis.looking_at(facing,up),p+facing*barrel_length),p)
