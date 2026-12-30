@tool
extends MeshInstance3D
## 在编辑器中绘制可调整长度的出生线，按线段的位置和朝向计算出生点。

## Full length of the spawn line along local Z, in metres.
@export_range(.1,200.,.1,"or_greater") var width := 11.:
    set(value):
        width=maxf(.1,value)
        if is_node_ready(): _draw_line()

func _validate_property(property):
    if property.name=="mesh": property.usage=PROPERTY_USAGE_NONE

func _ready():
    _draw_line()

func point(fraction: float) -> Vector3:
    var along := basis.z.slide(Vector3.UP).normalized()
    return position.slide(Vector3.UP)+along*width*clampf(fraction,-.5,.5)

func _draw_line():
    var a_side=name=="SpawnA"
    var sign_x=-1. if a_side else 1.
    var color=Color("b9d87d" if a_side else "ff7862")
    var strip=ImmediateMesh.new()
    var material=StandardMaterial3D.new()
    material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    material.vertex_color_use_as_albedo=true
    material.cull_mode=BaseMaterial3D.CULL_DISABLED
    strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
    _rect(strip,sign_x*.78,0,1.54,width,.013,Color("485e43" if a_side else "643e41"))
    _rect(strip,0,0,.079,width,.021,color)
    for end in [-1,1]: _rect(strip,0,end*width*.5,.47,.08,.025,color)
    strip.surface_end()
    mesh=strip
    var label=get_node_or_null("Team")
    if not label:
        label=Label3D.new()
        label.name="Team"
        label.font_size=128
        label.pixel_size=.013
        label.rotation.x=-PI/2
        add_child(label)
    label.text="A" if a_side else "B"
    label.modulate=color
    label.position=Vector3(sign_x*.79,.04,0)

func _rect(strip,x,z,w,h,y,color):
    strip.surface_set_color(color)
    for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
        strip.surface_add_vertex(Vector3(x+w*p.x*.5,y,z+h*p.y*.5))
