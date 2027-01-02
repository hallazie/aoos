extends Node3D
## 用同一套尺寸生成仓储区建筑、集装箱与掩体，将装饰几何合批并保留独立碰撞。

const Layout = preload("res://maps/sweep/layout.gd")
const Obstacle = preload("res://scripts/environment/obstacle.gd")
const IVORY = "e5d7bd"
const SLATE = "606879"
const DARK = "263541"
const WOOD = "9b623d"
const RED = "bc4035"
const BLUE = "177aa5"

class Block extends Obstacle:
    func _ready():
        body = StaticBody3D.new()
        var shape := CollisionShape3D.new()
        shape.shape = BoxShape3D.new()
        shape.shape.size = size
        body.add_child(shape)
        body.position.y = size.y*.5
        add_child(body)
        set_open(false)

var cover := Node3D.new()
var parts: Array[Transform3D] = []
var colors: Array[Color] = []

func _enter_tree():
    if has_node("Battlefield"): return
    cover.name = "Cover"
    add_child(cover)
    var field := preload("res://scripts/environment/battlefield.gd").new()
    field.name = "Battlefield"
    field.field_size = Layout.SIZE
    field.bounds = Rect2(-Layout.SIZE*.5,Layout.SIZE)
    add_child(field)
    var nav := preload("res://scripts/environment/navigation_region.gd").new()
    nav.name = "Navigation"
    add_child(nav)
    var ground := StaticBody3D.new()
    var floor_shape := CollisionShape3D.new()
    floor_shape.shape = WorldBoundaryShape3D.new()
    ground.add_child(floor_shape)
    add_child(ground)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-49,38,0)
    sun.shadow_enabled = true
    sun.light_color = Color("ffecd2")
    sun.light_energy = .67
    sun.directional_shadow_max_distance = 130.
    add_child(sun)
    _paving()
    _hangar(-20,-.5)
    _house(-18,-16,8,6,2,"b98679")
    _house(-5,12,10,8,2,"88909a")
    _house(-3,3,6,6,2,"d6c8b7")
    _house(2,-17,9,6,2,"d6cabb")
    _house(12,-18,6,5,2,"d9bdae")
    _house(21,-8,6,10,3,"e6d4b8")
    _tent(-7,-8)
    _tent(11,-5)
    _container(-10,-19,BLUE,false)
    _container(3,-10,RED,false)
    _container(-12,14,RED,true)
    _container(10,7,BLUE,true)
    _container(3,20,BLUE,false)
    _container(22,15,RED,true)
    for v in [[-22,12,6],[-10,6,5],[-11,-12,5],[2,-3,5],[6,11,7],
            [18,6,8],[15,18,7],[19,-15,4],[-12,20,5]]:
        _wall(v[0],v[1],v[2],.28)
    _wall(-11,-2,.28,6)
    _wall(16,-2,.28,6)
    for v in [[-14,-6],[-13,2],[-1,-4],[6,1],[6,15],[15,-13],[23,8],[-18,9],[16,13]]:
        _crates(v[0],v[1])
    # 低矮路障供队员蹲伏，并在同一位置起身射击。
    for point in [Vector3(-19,0,15),Vector3(-15.8,0,12.3),Vector3(-6,0,-14),Vector3(9,0,14)]:
        _barricade(point,false)
    for point in [Vector3(3,0,5),Vector3(13,0,2),Vector3(6,0,-14)]:
        _barricade(point,true)
    _tower(22,1)
    # 后巷的过街连廊保留地面通道。
    _box(Vector3(7.75,4.75,-17.4),Vector3(2.6,.54,1.8),"cec0ab")
    for i in 6:
        _box(Vector3(6.6+i*.45,5.1,-17.4),Vector3(.16,.19,2.),IVORY)
    for i in 7:
        _box(Vector3(9.7,4.7-i*.6,-15.16+i*.16),Vector3(1.,.09,.11),WOOD)
    for t in [-.51,.51]:
        _box(Vector3(9.7+t,2.65,-14.55),Vector3(.094,5.54,.09),WOOD,Basis(Vector3.RIGHT,-.26))
    _batch()

func _box(pos: Vector3, size: Vector3, tint: String, rotation := Basis.IDENTITY):
    parts.append(Transform3D(rotation.scaled_local(size),pos))
    colors.append(Color(tint).srgb_to_linear())

func _batch():
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    var cube := BoxMesh.new()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = .93
    cube.material = mat
    batch.mesh = cube
    batch.instance_count = parts.size()
    for i in parts.size():
        batch.set_instance_transform(i,parts[i])
        batch.set_instance_color(i,colors[i])
    var visual := MultiMeshInstance3D.new()
    visual.multimesh = batch
    visual.name = "Depot"
    add_child(visual)
    parts.clear()
    colors.clear()

func _block(label: String,x: float,z: float,w: float,h: float,d: float):
    var item := Block.new()
    item.name = label
    item.size = Vector3(w,h,d)
    if h<1.3: item.kind = Obstacle.Kind.BARRIER
    if label=="Freight": item.kind = Obstacle.Kind.CONTAINER
    item.position = Vector3(x,0,z)
    cover.add_child(item,true)

func _paving():
    _box(Vector3(0,-.42,0),Vector3(55,.76,47),"837e76")
    for i in 27:
        for j in 23:
            var tint = ["bab3a7","bdb6ab","bcb5aa","b9b3a9"][(i*7+j*11+i*j)%4]
            _box(Vector3(2*i-26,-.06,2*j-22),Vector3(1.973,.12,1.973),tint)
    for side in [-1,1]:
        _wall(27*side,0,.32,46)
        _wall(0,23*side,54,.32)
    for i in 9:
        _box(Vector3(-14,.006,-8+i*2),Vector3(.09,.01,1.15),"edda9b")
    for i in 4:
        _box(Vector3(-24+i*2,.006,15),Vector3(1.3,.01,.11),"f3e1b7")

func _wall(x,z,w,d):
    _block("Wall",x,z,w,2.25,d)
    var c := Vector3(x,1.1,z)
    _box(c,Vector3(w,2.2,d),"d4bf9c")
    _box(c+Vector3.UP*1.11,Vector3(w+.06,.1,d+.06),IVORY)
    var along := Vector3.RIGHT if w>d else Vector3.BACK
    var count := ceili(maxf(w,d)/3.6)
    for i in count+1:
        var p := c+along*(float(i)/count-.5)*maxf(w,d)
        _box(p,Vector3(.38,2.32,.38),"c1a786")
        _box(p+Vector3.UP*1.18,Vector3(.42,.12,.42),"b67b5f")

func _house(x,z,w,d,stories,tint):
    var h: float = stories*2.8
    _block("Barracks",x,z,w,h+.35,d)
    _box(Vector3(x,h*.5,z),Vector3(w,h,d),tint)
    _box(Vector3(x,h,z),Vector3(w,.16,d),SLATE)
    for i in 4:
        var rot := Basis(Vector3.UP,i*PI/2.)
        var span: float = w if i%2==0 else d
        var depth: float = d if i%2==0 else w
        var c := Vector3(x,0,z)+rot.z*depth*.5
        _box(c+Vector3.UP*(h+.15),Vector3(span+.18,.42,.21),IVORY,rot)
        _box(c+Vector3.UP*.18,Vector3(span,.36,.09),SLATE,rot)
        var count := floori(span/2.0)
        for level in stories:
            _box(c+Vector3.UP*(2.8*level+2.72),Vector3(span+.15,.11,.19),IVORY,rot)
            for j in count:
                var p: Vector3 = c+rot.x*span*((j+.5)/count-.5)+Vector3.UP*(level*2.8+1.53)
                if i==0 and j==1 and level==0:
                    _box(p-Vector3.UP*.36,Vector3(1.29,2.34,.14),DARK,rot)
                    _box(p+Vector3.UP*.87+rot.z*.25,Vector3(1.66,.14,.68),SLATE,rot)
                else:
                    _box(p,Vector3(1.07,1.52,.17),IVORY,rot)
                    _box(p+rot.z*.1,Vector3(.86,1.32,.09),DARK,rot)
                    _box(p+rot.z*.16,Vector3(.86,.055,.045),"8d9694",rot)
                    _box(p+rot.z*.16,Vector3(.05,1.32,.045),"8d9694",rot)
    if x>0:
        _box(Vector3(x-1,h+.43,z+.3),Vector3(1.8,.8,1.4),"a0a09a")
        for n in 6:
            _box(Vector3(x-1.7+.28*n,h+.85,z+.3),Vector3(.15,.08,1.),DARK)
        return
    for j in 3:
        _box(Vector3(x+.8*j-1,h+.48,z-.6),Vector3(.73,.8,.8),"dbac4d")
        _box(Vector3(x+.8*j-1,h+.89,z-.6),Vector3(.13,.04,.8),"f4d277")

func _hangar(x,z):
    _block("Warehouse",x,z,10,6,17)
    _box(Vector3(x,2.6,z),Vector3(10,5.2,17),"ab9986")
    for s in [-1,1]:
        _box(Vector3(x+s*2.55,5.79,z),Vector3(5.46,.28,17.7),"758195",Basis(Vector3.BACK,-s*.24))
        for j in 7:
            _box(Vector3(x+s*2.55,5.94,z-8+j*2.67),Vector3(5.46,.09,.12),"909aab",Basis(Vector3.BACK,-s*.24))
        _box(Vector3(x+s*5,4.03,z),Vector3(.13,.56,16.5),DARK)
        for j in 6:
            _box(Vector3(x+5*s,2.6,z-8.35+j*3.34),Vector3(.28,5.2,.28),IVORY)
        _box(Vector3(x,2.2,z+s*8.51),Vector3(6.6,4.4,.16),"695c53")
        for j in 12:
            _box(Vector3(x-3+j*.55,2.2,z+s*8.63),Vector3(.47,4.35,.1),"a27b57")
    _box(Vector3(x,6.51,z),Vector3(.28,.18,17.8),SLATE)

func _tent(x,z):
    _block("Tent",x,z,5,3,7)
    _box(Vector3(x,.89,z),Vector3(5,1.78,7),IVORY)
    for j in 12:
        var a := (j+.5)*PI/12.
        var y := 1.75+sin(a)*1.4
        _box(Vector3(x+cos(a)*2.5,y*.5,z),Vector3(.67*sin(a),y,6.98),"d8cbaf")
        _box(Vector3(x+cos(a)*2.5,y,z),Vector3(.69,.12,7.2),IVORY,Basis(Vector3.BACK,atan2(-1.4*cos(a),2.5*sin(a))))
    for s in [-1,1]:
        _box(Vector3(x,1,z+s*3.52),Vector3(1.52,2,.1),"3f3934")
        _box(Vector3(x,2.07,z+s*3.6),Vector3(1.78,.17,.27),"bba780")

func _container(x,z,tint,longitudinal):
    var rot := Basis(Vector3.UP,PI/2 if longitudinal else 0.)
    _block("Freight",x,z,2.6 if longitudinal else 6.,2.65,6. if longitudinal else 2.6)
    var c := Vector3(x,1.32,z)
    _box(c,Vector3(6,2.64,2.6),tint,rot)
    for j in 14:
        _box(c+rot.x*(j-6.5)*.43,Vector3(.12,2.72,2.7),Color(tint).darkened(.14).to_html(false),rot)
    for s in [-1,1]:
        for v in [-1,1]:
            _box(c+rot.x*3.04*s+rot.z*.66*v,Vector3(.08,2.45,.065),"505965",rot)

func _crates(x,z):
    _block("Crates",x,z,2.8,1.86,1.)
    for i in 3:
        for j in 2:
            var p := Vector3(x+(i-1)*.94,.47+j*.94,z)
            _box(p,Vector3(.92,.92,.92),"da9e58")
            for side in 4:
                var r := Basis(Vector3.UP,side*PI/2)
                for s in [-1,1]:
                    _box(p+r.z*.47+r.x*.42*s,Vector3(.085,.93,.05),WOOD,r)
                    _box(p+r.z*.48+Vector3.UP*.42*s,Vector3(.92,.085,.05),WOOD,r)
                    _box(p+r.z*.49,Vector3(1.12,.06,.05),WOOD,r*Basis(Vector3.BACK,s*PI/4))

func _tower(x,z):
    _block("Watch",x,z,2.7,4.2,2.7)
    for a in [-1,1]:
        for b in [-1,1]:
            _box(Vector3(x+a*1.2,2,z+b*1.2),Vector3(.16,4,.16),SLATE)
    _box(Vector3(x,2.8,z),Vector3(2.8,.22,2.8),SLATE)
    _box(Vector3(x,3.6,z),Vector3(2.45,1.6,2.45),"ca9a47")
    _box(Vector3(x,4.1,z),Vector3(2.49,.53,2.49),DARK)
    _box(Vector3(x,4.54,z),Vector3(3,.22,3),SLATE)

func _barricade(point: Vector3, along_z: bool):
    var rot := Basis(Vector3.UP,PI/2 if along_z else 0.)
    _block("Barricade",point.x,point.z,.55 if along_z else 3.4,.90,3.4 if along_z else .55)
    _box(point+Vector3.UP*.22,Vector3(3.4,.44,.55),"928775",rot)
    _box(point+Vector3.UP*.65,Vector3(3.4,.50,.33),"c7b89e",rot)
    for i in 4:
        _box(point+rot.x*(i-1.5)*.87+Vector3.UP*.79,Vector3(.41,.16,.35),"b17435",rot)
