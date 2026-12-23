extends Control

var player: CharacterBody3D
var active_finger := -1
var look_finger := -1
var joystick_center := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var look_last := Vector2.ZERO
var touch_mode := false
var action_finger := -1

const BUTTONS := ["F", "تعامل", "↑", "G", "+", "-", "در"]
const ACTIONS := ["drive", "interact", "jump", "engine_toggle", "gear_up", "gear_down", "door"]

func _ready() -> void:
    touch_mode = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 1000
    visible = true
    queue_redraw()

func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        queue_redraw()

func _input(event: InputEvent) -> void:
    if not touch_mode:
        return
    var screen := get_viewport_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            var button_index := _button_at(event.position, screen)
            if button_index >= 0:
                action_finger = event.index
                _tap_action(ACTIONS[button_index])
                get_viewport().set_input_as_handled()
            elif event.position.x < screen.x * 0.48 and active_finger == -1:
                active_finger = event.index
                # Use a floating joystick: begin at the finger's first touch so
                # taps anywhere in the left control area do not force full-speed movement.
                joystick_center = event.position
                _update_joystick(event.position)
            elif event.position.x >= screen.x * 0.48 and look_finger == -1:
                look_finger = event.index
                look_last = event.position
        else:
            if event.index == action_finger:
                action_finger = -1
                get_viewport().set_input_as_handled()
            if event.index == active_finger:
                active_finger = -1
                joystick_vector = Vector2.ZERO
                if player != null:
                    player.mobile_move_vector = Vector2.ZERO
                _release_movement()
                queue_redraw()
            if event.index == look_finger:
                look_finger = -1
    elif event is InputEventScreenDrag:
        if event.index == active_finger:
            _update_joystick(event.position)
        elif event.index == look_finger and player:
            var delta: Vector2 = event.position - look_last
            player.apply_touch_look(delta)
            look_last = event.position

func _button_at(pos: Vector2, screen: Vector2) -> int:
    var center_x := screen.x - 42.0
    if pos.x < center_x - 27.0:
        return -1
    for i in range(BUTTONS.size()):
        var center_y := screen.y - 38.0 - float(i) * 46.0
        if absf(pos.y - center_y) <= 24.0:
            return i
    return -1

func _update_joystick(pos: Vector2) -> void:
    var delta: Vector2 = (pos - joystick_center).limit_length(58.0)
    joystick_vector = delta / 58.0
    if player != null:
        player.mobile_move_vector = joystick_vector
    _set_action("move_left", joystick_vector.x < -0.25)
    _set_action("move_right", joystick_vector.x > 0.25)
    _set_action("move_forward", joystick_vector.y < -0.25)
    _set_action("move_back", joystick_vector.y > 0.25)
    queue_redraw()

func _set_action(action: String, pressed: bool) -> void:
    if pressed:
        Input.action_press(action)
    else:
        Input.action_release(action)

func _release_movement() -> void:
    for action in ["move_left", "move_right", "move_forward", "move_back"]:
        Input.action_release(action)

func _gui_input(_event: InputEvent) -> void:
    pass

func _tap_action(action: String) -> void:
    if action == "interact" and player and player.has_method("interact_now"):
        player.interact_now()
    elif action == "drive" and player and player.has_method("toggle_drive_now"):
        player.toggle_drive_now()
    elif action == "engine_toggle" and player and player.has_method("toggle_engine_now"):
        player.toggle_engine_now()
    elif action == "gear_up" and player and player.has_method("shift_gear_now"):
        player.shift_gear_now(1)
    elif action == "gear_down" and player and player.has_method("shift_gear_now"):
        player.shift_gear_now(-1)
    elif action == "door" and player and player.has_method("toggle_house_door_now"):
        player.toggle_house_door_now()
    elif action == "jump":
        Input.action_press("jump")
        Input.action_release("jump")

func _draw() -> void:
    if not touch_mode:
        return
    var screen := get_viewport_rect().size
    var center := joystick_center if active_finger != -1 else Vector2(92, screen.y - 92)
    draw_circle(center, 59, Color(0.02, 0.03, 0.04, 0.72))
    draw_arc(center, 59, 0.0, TAU, 48, Color(0.92, 0.92, 0.88, 0.85), 2.5)
    draw_circle(center + joystick_vector * 42.0, 24, Color(0.82, 0.88, 0.94, 0.88))
    for i in range(BUTTONS.size()):
        var pos := Vector2(screen.x - 42.0, screen.y - 38.0 - float(i) * 46.0)
        _draw_button(pos, BUTTONS[i])

func _draw_button(pos: Vector2, caption: String) -> void:
    draw_circle(pos, 21, Color(0.04, 0.07, 0.09, 0.88))
    draw_arc(pos, 21, 0.0, TAU, 32, Color(1.0, 0.72, 0.22, 0.98), 2.5)
    var font_size := 13 if caption.length() > 2 else 17
    var width := ThemeDB.fallback_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    draw_string(ThemeDB.fallback_font, pos + Vector2(-width * 0.5, 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
