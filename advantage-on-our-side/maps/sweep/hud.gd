extends CanvasLayer
## 显示清剿演练的开始、暂停、剩余人数和单位血条，支持在结算后重新部署。

const Phase = preload("res://core/time/game_clock.gd").Phase
const Role = preload("res://strategy/squads/member_intent.gd").Role
var game
var camera
var panel := PanelContainer.new()
var starting_hp := []
var title := Label.new()
var counts := Label.new()
var details := Label.new()
var medical := Label.new()
var roles := Label.new()
var action := Button.new()
var restart := Button.new()

class Marks extends Control:
    var hud
    func _draw():
        for unit in hud.game.force.units:
            var p: Vector3 = unit.global_position+Vector3.UP*2.1
            if hud.camera.is_position_behind(p): continue
            var xy: Vector2 = hud.camera.unproject_position(p)
            if unit==hud.game.force.squads[0].leader:
                draw_polyline(PackedVector2Array([xy+Vector2(-7,-7),xy+Vector2(0,-12),xy+Vector2(7,-7)]),Color("ffcf4a"),3.,true)
            if unit.team==0 and unit.intent and unit.intent.role==Role.COVER:
                draw_rect(Rect2(xy+Vector2(-19,-3),Vector2(4,6)),Color("ffc753"))
            if unit==hud.game.force.squads[0].brain.medic:
                draw_rect(Rect2(xy+Vector2(17,-2),Vector2(10,4)),Color("92ffb8"))
                draw_rect(Rect2(xy+Vector2(20,-5),Vector2(4,10)),Color("92ffb8"))
            var tint := Color("ff7759") if unit.team else Color("55ffe1")
            draw_rect(Rect2(xy-Vector2(14,3),Vector2(28,6)),Color("19252b"))
            draw_rect(Rect2(xy-Vector2(13,2),Vector2(26.*unit.health/unit.max_health,4)),tint)
            draw_colored_polygon(PackedVector2Array([xy+Vector2(-4,5),xy+Vector2(4,5),xy+Vector2(0,9)]),tint)

var marks := Marks.new()

func setup(operation, view):
    process_mode = PROCESS_MODE_ALWAYS
    game = operation
    for side in 2:
        var squad = game.force.squads.filter(func(s): return s.team==side).front()
        starting_hp.append(squad.members[0].max_health)
    camera = view
    marks.hud = self
    marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(marks)
    add_child(panel)
    panel.position = Vector2(18,18)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("122731ee")
    style.set_content_margin_all(16)
    style.set_corner_radius_all(7)
    panel.add_theme_stylebox_override("panel",style)
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation",9)
    panel.add_child(list)
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","PingFang SC"])
    panel.theme = Theme.new()
    panel.theme.default_font = font
    for item in [title,counts,roles,medical,details,action,restart]: list.add_child(item)
    restart.text = "重新部署"
    restart.focus_mode = Control.FOCUS_NONE
    restart.pressed.connect(game.redeploy)
    title.add_theme_font_size_override("font_size",22)
    roles.add_theme_font_size_override("font_size",14)
    medical.modulate = Color("92ffb8")
    medical.add_theme_font_size_override("font_size",15)
    roles.modulate = Color("ffdb88")
    title.modulate = Color("8cf2df")
    details.add_theme_font_size_override("font_size",14)
    details.modulate = Color("c6d7dc")
    action.custom_minimum_size = Vector2(212,39)
    action.focus_mode = Control.FOCUS_NONE
    action.pressed.connect(game.primary)
    var btn := StyleBoxFlat.new()
    btn.bg_color = Color("197566")
    btn.set_corner_radius_all(4)
    action.add_theme_stylebox_override("normal",btn)
    game.state_changed.connect(refresh)

func refresh():
    var phase = game.clock.phase
    title.text = "清剿   /   " + ["部署","搜索中","战术暂停","行动结束"][phase]
    var team = game.force.squads[0]
    var alive = team.survivors()
    var covering = alive.filter(func(u): return u.intent and u.intent.role==Role.COVER).size()
    roles.visible = phase!=Phase.FINISHED
    roles.text = "队长  %02d    跟随  %d" % [team.members.find(team.leader)+1,maxi(0,alive.size()-1)]
    if covering>0:
        if phase==Phase.RUNNING: title.text = "清剿   /   接敌"
        roles.text = "队长  %02d    掩护  %d    推进  %d" % [team.members.find(team.leader)+1,covering,alive.size()-covering]
    var medic = team.brain.medic
    medical.text = "医疗兵阵亡" if medic.dead else "急救包  ×%d" % medic.kits
    if medic.patient!=null and not medic.dead:
        var status := "前往救护"
        if medic.intent.aid!=medic.Intent.Aid.NONE:
            status = "自救" if medic.patient==medic else "包扎"
            status += "  %d%%" % int(100.*medic.elapsed/medic.DURATION)
        medical.text += "    "+status
        roles.text = "小队待命    伤员  %02d" % (team.members.find(medic.patient)+1)
    restart.visible = game.mission.result==game.mission.Result.WON
    if restart.visible:
        title.text = "清剿完成   /   " + ("战术暂停" if phase==Phase.PAUSED else "继续搜索")
    if phase==Phase.RUNNING and medic.patient!=null and not medic.dead:
        title.text = ("清剿完成" if restart.visible else "清剿")+"   /   救护中"
    if phase==Phase.FINISHED:
        title.text = "清剿   /   " + game.mission.RESULTS[game.mission.result]
    counts.text = "我方  %d 人     敌方  %d 人" % game.force.alive
    details.text = "我方 %d HP   ·   敌方 %d HP" % starting_hp if phase==Phase.DEPLOYMENT else "已用 %d 秒    ×%d" % [game.clock.elapsed,game.clock.speed]
    action.text = ["开始行动   Space","暂停   Space","继续   Space","重新部署"][phase]

func _process(_dt):
    marks.queue_redraw()
