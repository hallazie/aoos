extends NavigationRegion3D
## 为园区创建独立的导航地图，隔离厘米级栅格设置和寻路结果，离开场景时释放地图。

# Isolate the yard's centimetre raster and paths from other world regions.
var _map: RID

func _ready():
    _map = NavigationServer3D.map_create()
    NavigationServer3D.map_set_cell_size(_map, .01)
    NavigationServer3D.map_set_use_async_iterations(_map, false)
    NavigationServer3D.map_set_active(_map, true)
    set_navigation_map(_map)

func _exit_tree():
    if _map.is_valid():
        set_navigation_map(RID())
        NavigationServer3D.free_rid(_map)
