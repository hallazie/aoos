extends Node
## 将行动快捷键交给当前行动处理，战术暂停时仍接收指令。

const Phase = preload("res://core/time/game_clock.gd").Phase
var game

func setup(operation):
    game = operation
    process_mode = PROCESS_MODE_ALWAYS

func _input(event):
    if not (event is InputEventKey and event.pressed and not event.echo): return
    if not game: return
    if event.keycode == KEY_ESCAPE:
        game.toggle_pause_menu()
        get_viewport().set_input_as_handled()
        return
    if game.pause_menu.visible:
        if event.keycode == KEY_SPACE: get_viewport().set_input_as_handled()
        return
    if game.clock.phase == Phase.FINISHED: return
    match event.keycode:
        KEY_G, KEY_H:
            var id := "G" if event.keycode == KEY_G else "H"
            if not game.board.gates.has(id): return
            game.toggle_gate(id)
        KEY_SPACE: game.primary()
        KEY_1: game.set_speed(1)
        KEY_2: game.set_speed(2)
        KEY_4: game.set_speed(4)
        _: return
    get_viewport().set_input_as_handled()

