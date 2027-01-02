extends RefCounted
## 检查单位到枪口之间的遮挡，遇阻时处理撞击，否则按枪口姿态发射曳光弹。

const Tracer = preload("res://scripts/combat/tracer.gd")

func launch(unit: Node3D, pose: Transform3D, origin: Vector3, limited: bool) -> bool:
    var path := PhysicsRayQueryParameters3D.create(origin,pose.origin,Tracer.COVER)
    path.hit_from_inside = true
    var obstruction := unit.get_world_3d().direct_space_state.intersect_ray(path)
    if obstruction:
        Tracer.hit_cover(unit.get_parent(),obstruction,-pose.basis.z)
        return false
    Tracer.Effect.spawn(unit.get_parent(),Tracer.Effect.Kind.FLASH,pose.origin,-pose.basis.z)
    var round_node := Tracer.new()
    unit.get_parent().add_child(round_node)
    round_node.top_level = true
    var shot := pose
    var angle := randf()*TAU
    var deviation := deg_to_rad(unit.spread_degrees+unit.extra_spread)*sqrt(randf())
    shot.basis = pose.basis * Basis(Vector3(cos(angle),sin(angle),0),deviation)
    if limited:
        round_node.max_distance=maxf(.05,unit.attack_range-(pose.origin-unit.global_position).slide(Vector3.UP).length()+.15)
    round_node.launch(shot,unit.team,unit.bullet_speed,unit.damage)
    return true
