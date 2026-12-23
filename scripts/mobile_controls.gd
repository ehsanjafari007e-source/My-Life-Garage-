extends Control

var player: CharacterBody3D
var active_finger := -1
var look_finger := -1
var joystick_center := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var look_last := Vector2.ZERO
var touch_mode := false
var action_finger := -1

func _ready() -> void:
    touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
    mouse_filter = Control.MOUSE_FILTER_STOP
    queue_redraw()

func _input(event: InputEvent) -> void:
    if not touch_mode:
        return
    var screen := get_viewport_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x >= screen.x - 132 and event.position.y >= screen.y - 475:
                action_finger = event.index
                var from_bottom := screen.y - event.position.y
                if from_bottom <= 112:
                    _tap_action("drive")
                elif from_bottom <= 172:
                    _tap_action("interact")
                elif from_bottom <= 232:
                    _tap_action("jump")
                elif from_bottom <= 292:
                    _tap_action("engine_toggle")
                elif from_bottom <= 352:
                    _tap_action("gear_up")
                elif from_bottom <= 412:
                    _tap_action("gear_down")
                else:
                    _tap_door()
                get_viewport().set_input_as_handled()
            elif event.position.x < screen.x * 0.48 and active_finger == -1:
                active_finger = event.index
                joystick_center = Vector2(112, screen.y - 112)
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

func _update_joystick(pos: Vector2) -> void:
    var delta: Vector2 = (pos - joystick_center).limit_length(64.0)
    joystick_vector = delta / 64.0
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
        return
    if action == "drive" and player and player.has_method("toggle_drive_now"):
        player.toggle_drive_now()
        return
    Input.action_press(action)
    Input.action_release(action)

func _tap_door() -> void:
    var scene := get_tree().current_scene
    if scene and scene.has_method("toggle_house_door"):
        scene.toggle_house_door()

func _draw() -> void:
    if not touch_mode:
        return
    var screen := get_viewport_rect().size
    var center := Vector2(112, screen.y - 112)
    draw_circle(center, 66, Color(0.08, 0.08, 0.08, 0.24))
    draw_circle(center + joystick_vector * 48.0, 27, Color(0.85, 0.9, 0.95, 0.48))
    _draw_button(Vector2(screen.x - 76, screen.y - 80), "F")
    _draw_button(Vector2(screen.x - 76, screen.y - 140), "تعامل")
    _draw_button(Vector2(screen.x - 76, screen.y - 200), "↑")
    _draw_button(Vector2(screen.x - 76, screen.y - 260), "G")
    _draw_button(Vector2(screen.x - 76, screen.y - 320), "+")
    _draw_button(Vector2(screen.x - 76, screen.y - 380), "-")
    _draw_button(Vector2(screen.x - 76, screen.y - 440), "در")

func _draw_button(pos: Vector2, caption: String) -> void:
    draw_circle(pos, 29, Color(0.08, 0.08, 0.08, 0.35))
    draw_string(ThemeDB.fallback_font, pos + Vector2(-7, 7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
