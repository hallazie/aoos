extends Camera3D
## 围绕同一战场焦点控制相机，支持全景取景、缩放、旋转、平移和复位。

signal view_changed(orientation: Basis)

@export_range(2.5,10.,.1) var close_distance := 5.6
@export_range(1.,20.,.5) var close_pitch := 7.5
@export_range(40.,80.,1.) var overview_pitch := 64.
@export_range(.02,.4,.01) var wheel_step := .17
@export_range(.2,3.,.1) var drag_speed := 1.
## Horizontal orbit in degrees per pixel of middle-button drag.
@export_range(.05,1.,.01) var orbit_sensitivity := .25
const FOCUS_HEIGHT := 1.15
var focus := Vector3.ZERO
var _bounds: Rect2
var _overview_distance := 0.
var _distance := 0.
var _target := 0.
var _dragging := false
var _orbiting := false
var _yaw := 0.

func setup(bounds: Rect2):
    _bounds=bounds
    projection=Camera3D.PROJECTION_PERSPECTIVE
    keep_aspect=Camera3D.KEEP_HEIGHT
    make_current()
    _fit()
    get_viewport().size_changed.connect(_fit)
    get_window().focus_exited.connect(_stop_drag)

func _fit():
    var size=get_viewport().get_visible_rect().size
    if size.x<=0. or size.y<=0.: return
    var at_overview=is_equal_approx(_target,_overview_distance)
    var slope=tan(deg_to_rad(fov*.5))
    var angle=deg_to_rad(overview_pitch)
    var half=_bounds.size*.5+Vector2.ONE
    # Allow for the front edge being closer to the lens, including unit height.
    var depth=half.y*cos(angle)+1.2*sin(angle)
    var vertical=half.y*sin(angle)+1.2*cos(angle)
    _overview_distance=maxf(close_distance+1.,depth+maxf(half.x*size.y/size.x,vertical)/slope)
    far=maxf(250.,_overview_distance+_bounds.size.length()+10.)
    if at_overview:
        _target=_overview_distance
        _distance=_target
        _center()
    else:
        _target=minf(_target,_overview_distance)
        _distance=minf(_distance,_overview_distance)
    _place()

func _center():
    var center=_bounds.get_center()
    focus=Vector3(center.x,FOCUS_HEIGHT,center.y)

func _place():
    var end=minf(_overview_distance,close_distance*7.)
    var blend=smoothstep(0.,1.,log(_distance/close_distance)/log(end/close_distance))
    var pitch=deg_to_rad(lerpf(close_pitch,overview_pitch,blend))
    rotation=Vector3(-pitch,_yaw,0)
    position=focus+basis.z*_distance
    view_changed.emit(global_basis)

func _process(dt):
    if _distance==_target: return
    _distance=lerpf(_distance,_target,1.-exp(-14.*dt))
    if absf(_target-_distance)<.001: _distance=_target
    _place()

func set_menu_open(open: bool):
    _stop_drag()
    process_mode = PROCESS_MODE_DISABLED if open else PROCESS_MODE_ALWAYS

func _stop_drag():
    _dragging=false
    _orbiting=false

func _input(event):
    if _overview_distance<=0.: return
    if event is InputEventKey and event.pressed and event.keycode==KEY_HOME:
        _yaw=0.
        _center()
        _target=_overview_distance
        _place()
    elif event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_RIGHT:
            _dragging=event.pressed
        elif event.button_index==MOUSE_BUTTON_MIDDLE:
            _orbiting=event.pressed
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            var direction=-1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.
            var amount=event.factor if event.factor>0. else 1.
            _target=clampf(_target*exp(direction*wheel_step*amount),close_distance,_overview_distance)
    elif event is InputEventMouseMotion and _orbiting:
        _yaw=wrapf(_yaw-deg_to_rad(event.relative.x*orbit_sensitivity),-PI,PI)
        _place()
    elif event is InputEventMouseMotion and _dragging:
        # Near the horizon a ray through the cursor may never hit the ground.
        # Scale by focus depth instead, and cap the pitch correction.
        var scale_per_pixel=2.*_distance*tan(deg_to_rad(fov*.5))/maxf(1.,get_viewport().get_visible_rect().size.y)
        var pan=Vector2(event.relative.x,event.relative.y/maxf(.42,basis.z.y))
        # Positive yaw turns local +X toward world -Z.
        pan=pan.rotated(-_yaw)
        var point=(Vector2(focus.x,focus.z)-pan*scale_per_pixel*drag_speed).clamp(_bounds.position,_bounds.end)
        focus=Vector3(point.x,FOCUS_HEIGHT,point.y)
        _place()
