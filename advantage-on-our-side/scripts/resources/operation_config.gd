extends Resource
## 将地图布局与小队编制组合成行动配置，在生成单位前检查双方部署点数量。
class_name OperationConfig

const Profile = preload("res://scripts/resources/squad_profile.gd")

@export var layout: GDScript
@export var profiles: Array[Profile]

func valid() -> bool:
    if not layout or profiles.is_empty(): return false
    var constants := layout.get_script_constant_map()
    if not constants.has("DEPLOYMENT"): return false
    var anchors = constants.DEPLOYMENT
    if anchors.size() != 2: return false
    var count := 0
    for spec in profiles:
        if not spec or not spec.unit_scene or spec.size < 1 or spec.groups < 1: return false
        count += spec.groups
    return anchors[0].size() == count and anchors[1].size() == count
