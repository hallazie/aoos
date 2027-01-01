@tool
extends Node3D
## 绘制工业园区地面标线，检查场内位置并将越界坐标限制在园区范围内。

var bounds := Rect2(-36,-21,72,42)
const PAINT = preload("res://shaders/painted_surface.tres")

func inside(p: Vector3):
    return bounds.has_point(Vector2(p.x,p.z))

func constrain(p: Vector3):
    var q := Vector2(p.x,p.z).clamp(bounds.position,bounds.end)
    return Vector3(q.x,0,q.y)

func _paint(x,z,w,d,color,y=.008):
    var strip := MeshInstance3D.new()
    strip.mesh = BoxMesh.new()
    strip.mesh.size = Vector3(w,.01,d)
    strip.position = Vector3(x,y,z)
    strip.mesh.material = PAINT
    var pigment := Color(color).srgb_to_linear()
    strip.set_instance_shader_parameter("pigment",Vector3(pigment.r,pigment.g,pigment.b))
    strip.set_instance_shader_parameter("paving",true)
    strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(strip)

func _ready():
    _paint(0,0,72,42,"c2afa0",-.005)
    for x in [-16,0,16]:
        _paint(x,-14,16,14,"b19e87" if x else "78938e")
        _paint(x,14,15.8,13.8,"ab9989")
        for n in 5:
            _paint(x-6+n*3,-14,.05,13.5,"978773",.018)
    _paint(0,0,72,8,"696365")
    for s in [-1,1]:
        _paint(0,s*3.75,72,.12,"e3ae55",.019)
        _paint(s*30,0,.15,27,"f4e4c7",.016)
        for z in range(-12,13,3):
            _paint(s*32,z,4,.09,"f4e4c7",.016)
    for x in range(-35,36,4): _paint(x,0,1.9,.12,"bfc9c1",.02)
    for x in [-16,0,16]:
        for n in 7: _paint(x-1.5+n*.5,-7,.22,1.5,"edb64c",.024)
    for n in 7: _paint(8,-15.5+n*.5,1.5,.22,"edb64c",.024)
    for z in [-19,-9,9,19]:
        for x in [-26,26]:
            _paint(x,z,2.2,.17,"efc464",.018)
