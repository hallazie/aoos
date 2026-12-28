extends Node3D
## The leading edge sweeps the complete distance travelled each physics tick.
const LAYER_A = 1 << 16
const LAYER_B = 1 << 17
const COVER = 1 << 19
const EXPOSURE = .055
var max_distance := 60.
var speed: float
var damage: int
var distance := 0.
var tail := 0.
var stopped := false
var query := PhysicsRayQueryParameters3D.new()
var trail := Node3D.new()

func launch(pose: Transform3D, team: int, muzzle_speed: float, power: int):
    global_transform = pose.orthonormalized()
    speed = muzzle_speed
    damage = power
    query.collide_with_areas = true
    query.collide_with_bodies = true
    query.hit_from_inside = true
    query.collision_mask = COVER | (LAYER_B if team == 0 else LAYER_A)
    add_child(trail)
    var tint := Color("ff5826") if team else Color("ffd24a")
    _streak(.019,Color("fffbd5"),3.)
    _streak(.046,tint,.8)
    _streak(.085,tint,.18)
    trail.hide()

func _streak(radius: float, color: Color, energy: float):
    var mesh := CylinderMesh.new()
    mesh.height = 1.
    mesh.top_radius = radius
    mesh.bottom_radius = radius*.12
    mesh.radial_segments = 6
    mesh.rings = 0
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    mat.albedo_color = color * energy
    mat.albedo_color.a = 1.
    mesh.material = mat
    var line := MeshInstance3D.new()
    line.mesh = mesh
    line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    line.rotation.x = -PI/2
    trail.add_child(line)

func _physics_process(dt: float):
    var step := dt * speed
    if stopped:
        tail += step
    else:
        var next := minf(distance+step,max_distance)
        query.from = global_position - global_basis.z * distance
        query.to = global_position - global_basis.z * next
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        if hit:
            next = global_position.distance_to(hit.position)
            if hit.collider is StaticBody3D:
                hit.collider.get_parent().bullet_hit(hit.collider.name,hit.position,-global_basis.z)
            else:
                var area: Area3D = hit.collider
                var zone = area.shape_owner_get_owner(area.shape_find_owner(hit.shape))
                area.get_parent().take_damage(damage,hit.position,-global_basis.z*23.,String(zone.name))
            stopped = true
        distance = next
        stopped = stopped or distance >= max_distance
        tail = maxf(0.,distance-speed*EXPOSURE)
    var length := distance-tail
    if length <= .0001:
        queue_free()
        return
    trail.position.z = -(distance+tail)*.5
    trail.scale.z = length
    trail.show()
