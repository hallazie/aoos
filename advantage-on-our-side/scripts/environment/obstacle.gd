@tool
extends Node3D
## 以地面为局部原点，用同一组尺寸计算障碍物的占地、掩护位置和弹道遮挡，并处理门的开关。

enum Kind { WALL, BARRIER, CONTAINER, GATE, MACHINE }
@export var kind := Kind.WALL
@export var size := Vector3(4,2.7,.4)
@export var gate_id := ""
@export var tint := Color("647782")
var enabled := true
var body: StaticBody3D

func footprint() -> Vector2:
    return Vector2(size.x,size.z)*.5 + Vector2.ONE*.36

func cover_points() -> Array:
    var points := []
    if kind == Kind.GATE: return points
    var wide := size.x > size.z
    var along := Vector3.RIGHT if wide else Vector3.BACK
    var normal := Vector3.BACK if wide else Vector3.RIGHT
    var length := maxf(size.x,size.z)*.5
    var depth := minf(size.x,size.z)*.5
    var low := kind == Kind.BARRIER
    for side in [-1.,1.]:
        for end in [-1.,1.]:
            var origin := normal * float(side)*(depth+.62) + along * float(end)*maxf(.25,length-.53)
            var peek := origin if low else origin + along * float(end)*1.12
            points.append({"origin":origin,"peek":peek,"low":low,
                "lean":side*end*(1 if wide else -1),"outward":normal*float(side)})
    return points

func set_open(open: bool):
    enabled = not open
    visible = enabled
    body.collision_layer = 0 if open else 1 | (1<<19)

func is_metal_surface() -> bool:
    return kind in [Kind.CONTAINER,Kind.GATE,Kind.MACHINE]

func bullet_hit(_part,_point,_direction):
    pass

func _box(p: Vector3, dims: Vector3, color: Color):
    var block := MeshInstance3D.new()
    block.mesh = BoxMesh.new()
    block.mesh.size = dims
    block.mesh.material = preload("res://shaders/painted_surface.tres")
    var pigment := color.srgb_to_linear()
    block.set_instance_shader_parameter("pigment",Vector3(pigment.r,pigment.g,pigment.b))
    block.position = p
    add_child(block)
    return block

func _ready():
    body = StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = size
    body.add_child(shape)
    body.position.y = size.y*.5
    add_child(body)
    set_open(kind == Kind.GATE)
    _box(body.position,size,tint)
    var wide := size.x > size.z
    var along := Vector3.RIGHT if wide else Vector3.BACK
    var length := maxf(size.x,size.z)
    var width := minf(size.x,size.z)
    var dark := Color("3f4244")
    var yellow := Color("ffc255")
    if kind == Kind.WALL:
        _box(Vector3.UP*size.y,Vector3(size.x+.08,.12,size.z+.08),dark)
        _box(Vector3.UP*.55,Vector3(size.x+.04,.28,size.z+.04),Color("905947"))
        var posts := maxi(1,ceili(length/4.0))
        for n in posts+1:
            _box(along*(length*(float(n)/posts-.5))+body.position,Vector3(width+.14,size.y+.1,width+.14),tint.lightened(.15))
    elif kind == Kind.CONTAINER:
        var span := maxi(2,int(length/.36))
        for n in span:
            _box(along*(length*((n+.5)/span-.5))+body.position,
                Vector3(.09,size.y+.05,width+.05) if wide else Vector3(width+.05,size.y+.05,.09),tint.darkened(.18))
        for end in [-1,1]:
            _box(along*end*(length*.5-.1)+body.position,
                Vector3(.16,size.y+.1,width+.1) if wide else Vector3(width+.1,size.y+.1,.16),dark)
    elif kind == Kind.MACHINE:
        _box(Vector3.UP*size.y,Vector3(size.x*.84,.07,size.z*.84),dark)
        for n in 6:
            _box(Vector3(size.x*(n-2.5)/8,size.y+.06,0),Vector3(size.x*.065,.06,size.z*.64),Color("93a7ab"))
    else:
        for n in 5:
            _box(along*length*(n-2)/5+body.position,
                Vector3(length*.09,size.y+.02,width+.02) if wide else Vector3(width+.02,size.y+.02,length*.09),
                yellow if n%2 == 0 else dark)
