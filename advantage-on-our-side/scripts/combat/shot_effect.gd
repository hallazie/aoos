extends MultiMeshInstance3D
## 在战场坐标中批量绘制一次击发或命中的火焰、烟雾、碎屑和血滴，随模拟暂停并自动回收。

enum Kind { FLASH, DUST, METAL, BLOOD }
const LIFE = [.09, .62, .38, 4.0]
static var quad: QuadMesh
static var rng := RandomNumberGenerator.new()
var kind: Kind
var age := 0.
var floor_y := 0.
const Stains = preload("res://scripts/combat/blood_stains.gd")
var stains: Stains
var ray: PhysicsRayQueryParameters3D
var particles: Array[Particle] = []

class Particle:
    var landed := false
    var previous := Vector3.ZERO
    var velocity: Vector3
    var radius: float
    var color: Color
    var duration: float
    var soft: bool
    var gravity: float

static func spawn(parent: Node, type: Kind, point: Vector3, axis: Vector3, ground := 0.):
    var effect := new()
    effect.kind = type
    effect.floor_y = ground-point.y
    effect.top_level = true
    effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(effect)
    effect.set_physics_process(type==Kind.BLOOD)
    effect.set_process(type!=Kind.BLOOD)
    if type==Kind.BLOOD:
        effect.ray = PhysicsRayQueryParameters3D.new()
        effect.ray.collision_mask = 1 | (1<<19)
    effect.global_position = point
    effect._build(axis.normalized())
    effect._draw_particles()

func _add(v: Vector3, size: float, tint: Color, life: float, soft := false, gravity := 0.):
    var p := Particle.new()
    p.velocity = v
    p.radius = size
    p.color = tint
    p.duration = life
    p.soft = soft
    p.gravity = gravity
    particles.append(p)

func _scatter() -> Vector3:
    return Vector3(rng.randfn(),rng.randfn(),rng.randfn()).normalized()

func _build(axis: Vector3):
    if not quad:
        quad = QuadMesh.new()
        var mat := ShaderMaterial.new()
        mat.shader = preload("res://shaders/shot_effect.gdshader")
        quad.material = mat
    match kind:
        Kind.FLASH:
            _add(axis*.15,.34,Color("ff741593"),.09,true)
            for i in 5:
                _add(axis*.15+_scatter()*.16,.055,Color("ff9b29"),.065,true)
            _add(axis*rng.randf_range(.38,.54),.115,Color("fffac2"),.075,true)
        Kind.DUST, Kind.METAL:
            var metal := kind==Kind.METAL
            for i in (3 if metal else 9):
                var v := axis*rng.randf_range(.45,1.3)+_scatter()*.55+Vector3.UP*.45
                _add(v,.17 if metal else .28,Color("999da6aa" if metal else "dfc9aacc"),
                    rng.randf_range(.22,.38 if metal else .62),true)
            for i in (13 if metal else 6):
                var v := (axis+_scatter()*.96)*rng.randf_range(2.,5.5 if metal else 3.)
                _add(v,.013 if metal else .025,Color("ffbd45" if metal else "867660"),
                    rng.randf_range(.14,.34),false,10.)
            if metal: _add(Vector3.ZERO,.3,Color("fff498"),.09,true)
        Kind.BLOOD:
            for i in 8:
                _add(axis*rng.randf_range(-.65,2.)+_scatter()*.95,.23,
                    Color("b00915ce"),rng.randf_range(.17,.35),true,2.)
            for i in 13:
                var speed := rng.randf_range(3.,6.) if i<5 else rng.randf_range(-1.5,2.9)
                var v := axis*speed+_scatter()*1.2
                _add(v,rng.randf_range(.016,.047),Color("930912"),LIFE[kind],false,12.)
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_colors = true
    multimesh.use_custom_data = true
    multimesh.mesh = quad
    multimesh.instance_count = particles.size()
    for i in particles.size():
        var glow := 2. if kind==Kind.FLASH or (kind==Kind.METAL and (not particles[i].soft or particles[i].velocity.is_zero_approx())) else 0.
        var roughness := .085 if kind in [Kind.BLOOD,Kind.DUST] else 0.
        multimesh.set_instance_custom_data(i,Color(0. if particles[i].soft else 1.,glow,roughness,i*2.4))

func _process(delta: float):
    age += delta
    if age>=LIFE[kind]:
        queue_free()
    else:
        _draw_particles()

func _physics_process(delta: float):
    age += delta
    _draw_particles()

func _land(p: Particle, center: Vector3) -> bool:
    if age<=0.: return false
    # 仅对飞行中的血滴扫过的线段查询，地面没有碰撞体时用战场平面兜底。
    var ground := center.y<=floor_y
    if ground:
        var vy := p.velocity.y
        var landing := (vy+sqrt(maxf(0.,vy*vy-2.*p.gravity*floor_y)))/p.gravity
        center = (p.velocity*landing).slide(Vector3.UP)+Vector3.UP*floor_y
    ray.from = global_position+p.previous
    ray.to = global_position+center
    var hit := get_world_3d().direct_space_state.intersect_ray(ray)
    p.previous = center
    if hit.is_empty() and not ground: return false
    if not stains: stains = Stains.for_arena(get_parent())
    var velocity := p.velocity+Vector3.DOWN*p.gravity*age
    stains.splash(hit.get("position",ray.to),hit.get("normal",Vector3.UP),velocity,p.radius)
    return true

func _draw_particles():
    var camera := get_viewport().get_camera_3d()
    var view := camera.global_basis if camera else Basis.IDENTITY
    var settled := kind==Kind.BLOOD
    for i in particles.size():
        var p := particles[i]
        if p.landed: continue
        var fade := maxf(0.,1.-age/p.duration)
        var tint := p.color
        var center := p.velocity*age+Vector3.DOWN*(.5*p.gravity*age*age)
        var x := view.x*p.radius
        var y := view.y*p.radius
        if kind==Kind.FLASH:
            center = p.velocity*.5
            x = p.velocity*.6
            y = view.z.cross(x).normalized()*p.radius
            if i==0 or x.slide(view.z).length()<p.radius:
                x = view.x*p.radius
                y = view.y*p.radius
            tint.a *= sqrt(fade)
        elif p.soft:
            if fade>0.: settled = false
            var growth := 1.65-fade
            x *= growth
            y *= growth
            tint.a *= fade
        elif kind==Kind.BLOOD and _land(p,center):
            p.landed = true
            multimesh.set_instance_color(i,Color.TRANSPARENT)
            continue
        else:
            settled = false
            var velocity := p.velocity+Vector3.DOWN*p.gravity*age
            x = velocity.normalized()*(p.radius+velocity.length()*(.023 if kind==Kind.METAL else .009))
            y = view.z.cross(x).normalized()*p.radius
            if kind==Kind.METAL: tint = Color("ff5513").lerp(Color("fff5a3"),fade)
            tint.a *= fade
        multimesh.set_instance_color(i,tint.srgb_to_linear())
        multimesh.set_instance_transform(i,Transform3D(Basis(x*2.,y*2.,view.z),center))
    if settled: queue_free()
