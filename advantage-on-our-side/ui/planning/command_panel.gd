extends CanvasLayer

const Clock = preload("res://core/time/game_clock.gd")
const Phase = Clock.Phase
const Order = preload("res://strategy/orders/squad_order.gd")
const Brain = preload("res://strategy/squads/squad_brain.gd")
const Intent = preload("res://strategy/squads/member_intent.gd")
const Mission = preload("res://strategy/mission_manager.gd")
const COLORS = [Color("b9e98b"),Color("ff907f"),Color("ffcc72"),Color("d5e5ee")]
const STATUS = ["我方","敌方","争夺","中立"]
var game
var camera
var selected := 0
var cards := []
var tags := []
var markers := {}
var title := Label.new()
var summary := Label.new()
var stance := OptionButton.new()
var report := Label.new()
var roles := Label.new()
var shutters := {}
var goal := OptionButton.new()
var task := OptionButton.new()
var zone := OptionButton.new()
var action := Button.new()
var speeds := OptionButton.new()
var send := Button.new()
var cancel := Button.new()
var _draft := false
var bottom := HBoxContainer.new()
var font := SystemFont.new()

func setup(operation):
    game = operation
    process_mode = Node.PROCESS_MODE_ALWAYS
    camera = game.get_node("BattleCamera")
    camera.setup(game.arena.get_node("Battlefield").bounds.grow(5))
    font.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","PingFang SC"])
    var top := HBoxContainer.new()
    _panel(top,true)
    _panel(bottom,false)
    var map = game.board.map
    for label in ["夺取"+map.NAMES[map.OBJECTIVE],"守住"+map.NAMES[map.HOME],"全歼敌军"]:
        goal.add_item(label)
    goal.item_selected.connect(_mission)
    top.add_child(goal)
    top.add_child(title)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    for rate in Clock.SPEEDS: speeds.add_item("%d×" % rate)
    speeds.item_selected.connect(func(i): game.set_speed(Clock.SPEEDS[i]))
    for id in game.board.gates:
        var toggle := Button.new()
        toggle.pressed.connect(_toggle.bind(id))
        toggle.tooltip_text = "测试入口，门内有人时拒绝关闭"
        shutters[id] = toggle
        top.add_child(toggle)
    top.add_child(speeds)
    top.add_child(action)
    action.tooltip_text = "空格 暂停 / 继续    数字 1、2、4 切换速度"
    action.custom_minimum_size.x = 125
    action.pressed.connect(game.primary)
    var grid := GridContainer.new()
    grid.columns = 5
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom.add_child(grid)
    for i in game.force.squads.size():
        if game.force.squads[i].team != 0: continue
        var button := Button.new()
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_select.bind(i))
        button.set_meta("index",i)
        grid.add_child(button)
        cards.append(button)
    grid.columns = mini(5,cards.size())
    var orders := VBoxContainer.new()
    orders.custom_minimum_size.x = 350
    bottom.add_child(orders)
    orders.add_child(summary)
    orders.add_child(report)
    orders.add_child(roles)
    for label in [summary, report, roles]:
        label.clip_text = true
        label.add_theme_font_size_override("font_size",14)
    report.modulate = COLORS[2]
    roles.modulate = COLORS[3]
    var row := HBoxContainer.new()
    orders.add_child(row)
    for item in Order.TASKS: task.add_item(item)
    for item in game.board.map.NAMES: zone.add_item(item)
    for item in Order.STANCES: stance.add_item(item)
    stance.tooltip_text = "谨慎时遇敌先掩护，标准时根据压力轮换，激进时持续推进"
    for menu in [task,zone,stance]:
        menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        menu.item_selected.connect(_edit)
        row.add_child(menu)
    send.text = "下令"
    send.pressed.connect(_send)
    row.add_child(send)
    cancel.text = "撤销"
    cancel.tooltip_text = "停止当前命令，原地待命"
    cancel.pressed.connect(_cancel)
    row.add_child(cancel)
    for i in game.board.owners.size():
        _outline(game.board.map.polygons[i])
        var tag := Button.new()
        tag.add_theme_font_override("font",font)
        tag.add_theme_font_size_override("font_size",14)
        tag.pressed.connect(_target.bind(i))
        add_child(tag)
        tags.append(tag)
    for link in game.board.connections:
        if link.gate.is_empty(): continue
        var label := Label3D.new()
        label.text = link.gate
        label.font_size = 48
        label.outline_size = 16
        label.pixel_size = .025
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        label.modulate = Color("ffda70")
        label.no_depth_test = true
        label.position = link.point + Vector3.UP*3.2
        game.arena.add_child(label)
    camera.view_changed.connect(_place)
    bottom.resized.connect(_place)
    var ring := TorusMesh.new()
    ring.inner_radius = .49
    ring.outer_radius = .56
    ring.material = StandardMaterial3D.new()
    ring.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    ring.material.albedo_color = Color("fff4ad")
    for unit in game.force.units:
        if unit.team != 0: continue
        var marker := MeshInstance3D.new()
        marker.mesh = ring
        marker.position.y = .055
        marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        unit.add_child(marker)
        markers[unit] = marker

func _panel(content, top):
    var panel := PanelContainer.new()
    panel.theme = Theme.new()
    panel.theme.default_font = font
    panel.theme.default_font_size = 15
    var style := StyleBoxFlat.new()
    style.bg_color = Color("101e29ed")
    style.set_content_margin_all(9)
    panel.add_theme_stylebox_override("panel",style)
    add_child(panel)
    panel.add_child(content)
    content.add_theme_constant_override("separation",12)
    panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
    if not top: panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _outline(poly):
    var mesh := ImmediateMesh.new()
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color("fff1bb")
    mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,material)
    for n in poly.size()+1:
        var p = poly[n%poly.size()]
        mesh.surface_add_vertex(Vector3(p.x,.04,p.y))
    mesh.surface_end()
    var line := MeshInstance3D.new()
    line.mesh = mesh
    game.arena.add_child(line)

func _place(_basis = null):
    for i in tags.size():
        var local = game.board.center(i)
        if game.board.map.has_method("label_point"): local = game.board.map.label_point(i, local)
        var p = game.arena.to_global(local)
        var tag = tags[i]
        tag.reset_size()
        tag.position = camera.unproject_position(p)-tag.size*.5
        tag.visible = not camera.is_position_behind(p) and tag.position.y > 55 and tag.position.y+tag.size.y < bottom.global_position.y-8

func _toggle(id: String):
    if not game.set_gate(id, not game.board.gates[id]):
        shutters[id].text = id + " 有人"

func _input(event):
    if not (event is InputEventKey and event.pressed and not event.echo): return
    if game.clock.phase == Phase.FINISHED: return
    match event.keycode:
        KEY_G, KEY_H:
            var id := "G" if event.keycode == KEY_G else "H"
            if not shutters.has(id): return
            _toggle(id)
        KEY_SPACE: game.primary()
        KEY_1: game.set_speed(1)
        KEY_2: game.set_speed(2)
        KEY_4: game.set_speed(4)
        _: return
    get_viewport().set_input_as_handled()

func _select(i):
    selected = i
    _draft = false
    refresh()

func _mission(index):
    if game.clock.phase == Phase.DEPLOYMENT:
        game.mission.select(index)
    refresh()

func _edit(_index):
    _draft = true
    refresh()

func _target(index):
    zone.select(index)
    _send()

func _send():
    _draft = false
    if not game.issue(selected, task.selected, zone.selected, stance.selected): refresh()

func _cancel():
    _draft = false
    if not game.cancel(selected): refresh()

func refresh():
    var clock = game.clock
    var board = game.board
    var force = game.force
    var ended = clock.phase == Phase.FINISHED
    for id in shutters:
        shutters[id].disabled = ended
        shutters[id].text = id + (" 开" if board.gates[id] else " 关")
    goal.tooltip_text = ["三小时内，任一整点控制"+board.map.NAMES[board.map.OBJECTIVE],"连续三个整点控制"+board.map.NAMES[board.map.HOME],"三小时内消灭全部敌人"][game.mission.goal]
    goal.disabled = clock.phase != Phase.DEPLOYMENT
    speeds.disabled = ended
    speeds.select(Clock.SPEEDS.find(clock.speed))
    action.text = ["开始行动","暂停","继续","重新部署"][clock.phase]
    var phase = ["部署","行动中","战术暂停",Mission.RESULTS[game.mission.result]][clock.phase]
    title.text = "%s   %s / %02d:00    我方 %d   敌方 %d   物资 %d" % [
        phase,clock.display(),game.mission.limit,force.alive[0],force.alive[1],force.supplies[0]]
    if ended:
        title.text = "%s   %s   我方减员 %d   敌方减员 %d   物资 %d" % [
            phase,clock.display(),game.starting_counts[0]-force.alive[0],game.starting_counts[1]-force.alive[1],force.supplies[0]]
    for button in cards:
        var i = button.get_meta("index")
        var s = force.squads[i]
        var count = s.survivors().size()
        var cmd = s.order
        var caption = board.map.NAMES[cmd.region] + " · " + Order.TASKS[cmd.task]
        if not cmd.active(): caption = Order.STATES[cmd.status]
        var executing = cmd.status == Order.Status.EXECUTING
        var state = Brain.STATES[s.brain.state] if executing else Order.STATES[cmd.status]
        var request = _request(s.brain.memory) if executing else ""
        if not request.is_empty(): state = "！" + state
        if count == 0: state = "全队阵亡"
        button.text = "%s  %d/%d\n%s\n%s" % [s.title,count,s.members.size(),caption,state]
        button.tooltip_text = request if executing else cmd.reason
        button.modulate = COLORS[0] if i == selected else (COLORS[2] if request else Color.WHITE)
    var squad = force.squads[selected]
    var order = squad.order
    for unit in markers:
        markers[unit].visible = unit in squad.members and not unit.dead
    task.disabled = ended or squad.survivors().is_empty()
    if task.disabled: _draft = false
    if not _draft:
        stance.select(order.stance)
        task.select(order.task)
        zone.select(order.region)
    summary.text = squad.title + " · " + Order.STATES[order.status]
    if order.reason: summary.text += " · " + order.reason
    if squad.profile.skill == "medic": summary.text += " · 药包 %d" % squad.kits
    report.text = order.reason
    roles.text = "选择任务、地区和倾向后下令"
    if order.status == Order.Status.EXECUTING:
        var brain = squad.brain
        var info = brain.memory
        summary.text = "%s · %s · %s · %s" % [squad.title, board.map.NAMES[order.region], Order.TASKS[order.task], Order.STANCES[order.stance]]
        if squad.profile.skill == "medic": summary.text += " · 药包 %d" % squad.kits
        report.text = Brain.STATES[brain.state]
        if brain.reason: report.text += " · " + brain.reason
        if info.request: report.text += " · " + _request(info)
        elif info.supported: report.text += " · 支援已到"
        var actions := PackedStringArray()
        for u in squad.survivors():
            if u.intent: actions.append(Intent.LABELS[u.intent.role])
        roles.text = "接触 %d   伤员 %d   %s" % [info.contacts.size(),info.wounded.size()," / ".join(actions)]
    if _draft: roles.text = "待下令 · 点击地区可直接提交"
    report.tooltip_text = report.text
    stance.disabled = task.disabled or task.selected in [Order.Task.MOVE,Order.Task.WITHDRAW,Order.Task.REGROUP]
    zone.disabled = task.disabled
    send.disabled = task.disabled
    cancel.disabled = task.disabled or not order.active()
    for n in Order.TASKS.size(): task.set_item_disabled(n,not squad.allows(n))
    for i in tags.size():
        var owner = board.owners[i]
        var tag = tags[i]
        tag.text = ("◆ " if order.active() and i == order.region else "") + board.map.NAMES[i] + " · " + STATUS[owner]
        if board.progress[i] > 0 and board.progress[i] < 1:
            tag.text = board.map.NAMES[i] + " · " + STATUS[board.claimants[i]] + " %d%%" % int(board.progress[i]*100)
        if board.intel[0].has(i): tag.text += "  敌%d" % board.intel[0][i]
        tag.tooltip_text = "剩余物资 %d" % board.stock[i]
        tag.modulate = COLORS[board.claimants[i] if board.claimants[i] >= 0 else owner]
        tag.disabled = task.disabled
        tag.mouse_filter = Control.MOUSE_FILTER_IGNORE if task.disabled else Control.MOUSE_FILTER_STOP
    _place()


func _request(info) -> String:
    if info.request.is_empty(): return ""
    var area = game.board.map.NAMES[info.request_region] if info.request_region >= 0 else "边界"
    return area + " " + info.request
