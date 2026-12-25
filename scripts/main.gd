extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const PERSON_ANIMATION_SCRIPT = preload("res://scripts/person_animation.gd")
const CAR_SCRIPT = preload("res://scripts/car.gd")
const MOBILE_SCRIPT = preload("res://scripts/mobile_controls.gd")
const TRAFFIC_SCRIPT = preload("res://scripts/traffic_vehicle.gd")
const ANIMAL_SCRIPT = preload("res://scripts/animal.gd")

var player: CharacterBody3D
var status_label: Label
var help_label: Label
var interaction_label: Label
var money := 120
var day := 1
var hunger := 100
var thirst := 100
var thirst_timer := 0.0
var hud_refresh_timer := 0.0
var hunger_label: Label
var thirst_label: Label
var vehicle_status_label: Label
var message_time := 0.0
var dialogue_queue: Array[String] = []
var world_clock := 8.0
var weather_state := 0
var sun_light: DirectionalLight3D
var hunger_timer := 0.0
var autosave_timer := 0.0
var repair_timer := 0.0
var last_repair_second := -1
var car_under_repair: Node3D = null
var menu_layer: CanvasLayer
var game_started := false
var story_step := 0
var story_elapsed := 0.0
var story_finished := false
var chicken_story_stage := 0
var story_chicken: Node3D
var story_neighbor: Node3D
var corn_pickup_visual: Node3D
var house_door: Node3D
var house_door_open := false
var job_menu_layer: CanvasLayer
var wallet_button: Button
var wallet_layer: CanvasLayer
var car_dealer_layer: CanvasLayer
var pause_layer: CanvasLayer
var pause_button: Button
var active_job := ""
var car_owned := true
var job_last_day := {"delivery": -1, "taxi": -1, "repair": -1}

func _ready() -> void:
    _setup_input()
    _make_environment()
    _make_ground()
    _make_road()
    _make_buildings()
    _make_mechanic()
    _make_town_people()
    _make_story_points()
    _make_gas_station()
    _make_interactables()
    _make_trees()
    _make_track()
    _make_street_details()
    _make_village_details()
    _make_landscape_detail()
    _make_player()
    # Park the player's own car in the open driveway beside the home, clearly visible at spawn.
    _make_car(Vector3(-24.0, 0.0, -4.5))
    _make_traffic()
    _make_animals()
    _make_chicken_story()
    _make_ui()
    _make_mobile_controls()
    _load_game()
    _refresh_hud()
    _make_main_menu()
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    for parked_car in get_tree().get_nodes_in_group("drivable_car"):
        parked_car.set_physics_process(false)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
    if not game_started:
        return
    if event.is_action_pressed("save_game"):
        save_game()
        show_message("بازی ذخیره شد.")
    elif event.is_action_pressed("load_game"):
        load_game()

func _process(delta: float) -> void:
    if not game_started:
        return
    hud_refresh_timer += delta
    if hud_refresh_timer >= 0.35:
        hud_refresh_timer = 0.0
        _refresh_hud()
    if car_under_repair != null:
        if repair_timer > 0.0:
            repair_timer = maxf(0.0, repair_timer - delta)
            var seconds_left := int(ceil(repair_timer))
            if seconds_left != last_repair_second:
                last_repair_second = seconds_left
                _refresh_hud()
            if repair_timer <= 0.0:
                car_under_repair.condition = 100.0
                show_message("تعمیر ماشین تمام شد! با E از تعمیرکار تحویل بگیر.")
                _refresh_hud()
                save_game()
    world_clock += delta * 0.025
    if world_clock >= 24.0:
        world_clock = 0.0
        day += 1
        _refresh_hud()
    _update_daylight()
    hunger_timer += delta
    thirst_timer += delta
    autosave_timer += delta
    var needs_changed := false
    if hunger_timer >= 60.0:
        hunger = maxi(0, hunger - 1)
        hunger_timer = 0.0
        needs_changed = true
    if thirst_timer >= 45.0:
        thirst = maxi(0, thirst - 1)
        thirst_timer = 0.0
        needs_changed = true
    if needs_changed:
        _refresh_hud()
    if autosave_timer >= 30.0:
        save_game()
        autosave_timer = 0.0
    if message_time > 0.0:
        message_time -= delta
        if message_time <= 0.0:
            var dialogue_panel = get_meta("dialogue_panel", null)
            if dialogue_panel:
                dialogue_panel.visible = false
            if help_label:
                help_label.text = ""
            if not dialogue_queue.is_empty():
                _display_next_character_dialogue()
            _refresh_hud()
    _update_chicken_story(delta)
    _update_interaction_hint()



func _finish_story() -> void:
    if story_finished:
        return
    story_finished = true
    game_started = false
    save_game()
    if player:
        player.set_physics_process(false)
        player.set_process_unhandled_input(false)
    for vehicle in get_tree().get_nodes_in_group("drivable_car"):
        vehicle.set_physics_process(false)
    # Let the final story dialogue remain visible before the credits screen.
    await get_tree().create_timer(4.0).timeout
    var ending_layer := CanvasLayer.new()
    ending_layer.layer = 1000
    add_child(ending_layer)
    var black_screen := ColorRect.new()
    black_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    black_screen.color = Color.BLACK
    black_screen.mouse_filter = Control.MOUSE_FILTER_STOP
    ending_layer.add_child(black_screen)
    var credit := Label.new()
    credit.text = "طراح بازی: مهدی جعفری"
    credit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    credit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    credit.add_theme_font_size_override("font_size", 30)
    credit.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
    black_screen.add_child(credit)
    await get_tree().create_timer(4.0).timeout
    if is_instance_valid(ending_layer):
        ending_layer.queue_free()
    _make_main_menu()

func _style_menu_button(button: Button, accent: bool = false) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.16, 0.19, 0.20, 1.0) if not accent else Color(0.62, 0.34, 0.07, 1.0)
    normal.border_color = Color(0.42, 0.45, 0.43, 1.0) if not accent else Color(1.0, 0.72, 0.22, 1.0)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(10)
    normal.content_margin_left = 12
    normal.content_margin_right = 12
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.23, 0.27, 0.27, 1.0) if not accent else Color(0.78, 0.45, 0.09, 1.0)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.10, 0.13, 0.14, 1.0)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.82, 0.42))

func _make_main_menu() -> void:
    menu_layer = CanvasLayer.new()
    menu_layer.layer = 20
    add_child(menu_layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    menu_layer.add_child(root)
    var cover := TextureRect.new()
    cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cover.texture = load("res://assets/game_cover.svg")
    cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(cover)
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.015, 0.025, 0.035, 0.22)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(shade)

    var panel := Panel.new()
    panel.position = Vector2(28, 145)
    panel.size = Vector2(318, 355)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.04, 0.05, 0.94)
    panel_style.border_color = Color(0.94, 0.65, 0.20, 1.0)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(20)
    panel_style.shadow_color = Color(0, 0, 0, 0.48)
    panel_style.shadow_size = 14
    panel.add_theme_stylebox_override("panel", panel_style)
    root.add_child(panel)

    var title := Label.new()
    title.text = "MY LIFE GARAGE"
    title.position = Vector2(20, 14)
    title.size = Vector2(278, 48)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 25)
    title.add_theme_color_override("font_color", Color(1.0, 0.76, 0.27))
    panel.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "زندگی، ماشین و کلی دردسر!"
    subtitle.position = Vector2(18, 60)
    subtitle.size = Vector2(282, 28)
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color(0.88, 0.91, 0.89))
    panel.add_child(subtitle)

    var buttons := VBoxContainer.new()
    buttons.position = Vector2(28, 101)
    buttons.size = Vector2(262, 232)
    buttons.add_theme_constant_override("separation", 9)
    panel.add_child(buttons)

    var start_button := Button.new()
    start_button.text = "▶   شروع بازی"
    start_button.custom_minimum_size = Vector2(262, 54)
    start_button.add_theme_font_size_override("font_size", 21)
    buttons.add_child(start_button)
    _style_menu_button(start_button, true)
    start_button.pressed.connect(_start_game)

    var continue_button := Button.new()
    continue_button.text = "ادامه بازی"
    continue_button.custom_minimum_size = Vector2(262, 48)
    continue_button.add_theme_font_size_override("font_size", 19)
    buttons.add_child(continue_button)
    _style_menu_button(continue_button)
    continue_button.pressed.connect(_continue_game)
    continue_button.disabled = story_finished

    var settings_button := Button.new()
    settings_button.text = "تنظیمات"
    settings_button.custom_minimum_size = Vector2(262, 48)
    settings_button.add_theme_font_size_override("font_size", 19)
    buttons.add_child(settings_button)
    _style_menu_button(settings_button)
    settings_button.pressed.connect(_show_menu_settings)

    var exit_button := Button.new()
    exit_button.text = "خروج از بازی"
    exit_button.custom_minimum_size = Vector2(262, 48)
    exit_button.add_theme_font_size_override("font_size", 19)
    buttons.add_child(exit_button)
    _style_menu_button(exit_button)
    exit_button.pressed.connect(_exit_game)

    var footer := Label.new()
    footer.text = "تعمیرگاه حاجی آچار منتظرته!"
    footer.position = Vector2(15, 330)
    footer.size = Vector2(288, 20)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 13)
    footer.add_theme_color_override("font_color", Color(0.77, 0.80, 0.75))
    panel.add_child(footer)

    var welcome_panel := Panel.new()
    welcome_panel.position = Vector2(390, 410)
    welcome_panel.size = Vector2(540, 92)
    var welcome_style := StyleBoxFlat.new()
    welcome_style.bg_color = Color(0.025, 0.04, 0.05, 0.82)
    welcome_style.border_color = Color(0.83, 0.61, 0.28, 0.9)
    welcome_style.set_border_width_all(1)
    welcome_style.set_corner_radius_all(15)
    welcome_panel.add_theme_stylebox_override("panel", welcome_style)
    root.add_child(welcome_panel)

    var welcome := Label.new()
    welcome.text = "به دهکده خوش اومدی!"
    welcome.position = Vector2(16, 8)
    welcome.size = Vector2(508, 34)
    welcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    welcome.add_theme_font_size_override("font_size", 23)
    welcome.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
    welcome_panel.add_child(welcome)

    var description := Label.new()
    description.text = "با ماشینت رانندگی کن، کار انجام بده و قصهٔ زندگی‌ات رو بساز."
    description.position = Vector2(14, 45)
    description.size = Vector2(512, 28)
    description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    description.add_theme_font_size_override("font_size", 15)
    description.add_theme_color_override("font_color", Color(0.94, 0.94, 0.89))
    welcome_panel.add_child(description)

func _start_game() -> void:
    story_elapsed = 0.0
    story_step = 0
    story_finished = false
    active_job = ""
    game_started = true
    save_game()
    if player:
        player.set_physics_process(true)
        player.set_process_unhandled_input(true)
    for parked_car in get_tree().get_nodes_in_group("drivable_car"):
        parked_car.set_physics_process(true)
    if menu_layer:
        menu_layer.queue_free()
        menu_layer = null
    chicken_story_stage = 0
    if story_chicken:
        story_chicken.position = Vector3(8.0, 0.0, 18.0)
        story_chicken.visible = true
    if story_neighbor:
        story_neighbor.position = Vector3(13.0, 0.0, 19.0)
        story_neighbor.visible = true
    if corn_pickup_visual:
        corn_pickup_visual.visible = true
    show_message("فصل اول: اول برو پیش همسایه؛ مرغش دوباره فرار کرده!")

func _continue_game() -> void:
    _load_game()
    story_finished = false
    game_started = true
    if player:
        player.set_physics_process(true)
        player.set_process_unhandled_input(true)
    for parked_car in get_tree().get_nodes_in_group("drivable_car"):
        parked_car.set_physics_process(true)
    if menu_layer:
        menu_layer.queue_free()
        menu_layer = null
    show_message("ادامه داستان: از همان مرحله و مأموریت ذخیره‌شده ادامه می‌دهیم.")

func _show_menu_settings() -> void:
    if menu_layer == null:
        return
    var root := menu_layer.get_child(0) as Control
    for child in root.get_children():
        if child is Panel:
            child.queue_free()
    var panel := Panel.new()
    panel.position = Vector2(48, 54)
    panel.size = Vector2(390, 450)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.07, 0.085, 0.09, 0.97)
    style.border_color = Color(0.88, 0.62, 0.12, 1.0)
    style.set_border_width_all(3)
    style.set_corner_radius_all(18)
    panel.add_theme_stylebox_override("panel", style)
    root.add_child(panel)
    var title := Label.new()
    title.text = "تنظیمات"
    title.position = Vector2(25, 35)
    title.size = Vector2(340, 60)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 30)
    panel.add_child(title)
    var info := Label.new()
    info.text = "حالت تصویر: افقی\nکیفیت: متعادل و مناسب گوشی\nافکت‌های سنگین: محدود"
    info.position = Vector2(30, 150)
    info.size = Vector2(330, 180)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size", 20)
    panel.add_child(info)
    var back := Button.new()
    back.text = "بازگشت به منو"
    back.position = Vector2(45, 350)
    back.size = Vector2(300, 58)
    back.add_theme_font_size_override("font_size", 22)
    panel.add_child(back)
    back.pressed.connect(_rebuild_main_menu)

func _rebuild_main_menu() -> void:
    if menu_layer:
        menu_layer.queue_free()
        menu_layer = null
    _make_main_menu()

func _exit_game() -> void:
    get_tree().quit()

func _setup_input() -> void:
    var bindings := {
        "move_left": KEY_A, "move_right": KEY_D,
        "move_forward": KEY_W, "move_back": KEY_S,
        "jump": KEY_SPACE, "interact": KEY_E, "drive": KEY_F,
        "engine_toggle": KEY_G, "gear_up": KEY_X, "gear_down": KEY_Z, "clutch": KEY_C,
        "save_game": KEY_F5, "load_game": KEY_F9
    }
    for action in bindings:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        var event := InputEventKey.new()
        event.physical_keycode = bindings[action]
        InputMap.action_add_event(action, event)

func _make_environment() -> void:
    # Use a flat daytime background and ambient-only illumination.
    # This avoids the large procedural-sky and per-light GLES3 shader variants
    # that exceed the fragment-uniform limit on some older Android GPUs.
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.42, 0.62, 0.78, 1.0)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.78, 0.82, 0.88)
    env.ambient_light_energy = 1.0
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    env.fog_enabled = false
    env.adjustment_enabled = false
    env.ssao_enabled = false
    world_env.environment = env
    add_child(world_env)
    sun_light = null

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.position = pos
    var mesh := MeshInstance3D.new()
    var shape_mesh := BoxMesh.new()
    shape_mesh.size = size
    mesh.mesh = shape_mesh
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.roughness = 0.92
    mesh.material_override = mat
    body.add_child(mesh)
    # Tiny decorative props should not become invisible ankle-high blockers.
    var collider_volume := size.x * size.y * size.z
    if collider_volume >= 0.85 or (size.x >= 1.0 and size.z >= 0.65):
        var collision := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        collision.shape = shape
        body.add_child(collision)
    else:
        body.collision_layer = 0
        body.collision_mask = 0
    parent.add_child(body)
    return body

func _update_daylight() -> void:
    var daylight: float = clampf((sin((world_clock - 6.0) / 24.0 * TAU) + 0.15) * 0.75 + 0.35, 0.12, 1.0)
    if sun_light:
        sun_light.light_energy = daylight * (0.55 if weather_state == 1 else 1.0)
        sun_light.rotation_degrees.x = -20.0 - daylight * 55.0

func _make_ground() -> void:
    _box(self, Vector3(220, 0.5, 220), Vector3(0, -0.3, 0), Color(0.24, 0.31, 0.22))
    # Sparse darker soil patches break up the flat green plane without heavy textures.
    for i in range(34):
        var x := float((i * 29) % 190) - 95.0
        var z := float((i * 41) % 190) - 95.0
        if abs(x) < 10.0 and abs(z) < 48.0:
            continue
        var patch := MeshInstance3D.new()
        var patch_mesh := BoxMesh.new()
        patch_mesh.size = Vector3(1.4 + float(i % 4) * 0.45, 0.012, 1.0 + float(i % 3) * 0.35)
        patch.mesh = patch_mesh
        patch.position = Vector3(x, -0.035, z)
        var patch_mat := StandardMaterial3D.new()

        patch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        patch_mat.albedo_color = Color(0.20, 0.27, 0.19, 0.72)
        patch_mat.roughness = 1.0
        patch.material_override = patch_mat
        add_child(patch)

func _make_road() -> void:
    # Gravel shoulders and thin road-edge markings add depth without heavy textures.
    _box(self, Vector3(15.5, 0.08, 200), Vector3(0, -0.02, 0), Color(0.34, 0.32, 0.25))
    _box(self, Vector3(12, 0.12, 200), Vector3(0, 0.02, 0), Color(0.075, 0.085, 0.095))
    # Narrow asphalt repair seams and occasional worn patches.
    for z in range(-88, 96, 24):
        _box(self, Vector3(0.035, 0.006, 5.5), Vector3(-2.8, 0.085, z), Color(0.19, 0.19, 0.18))
        _box(self, Vector3(0.06, 0.006, 3.0), Vector3(3.1, 0.085, z + 7), Color(0.16, 0.17, 0.17))
    for edge_x in [-5.65, 5.65]:
        _box(self, Vector3(0.10, 0.035, 180), Vector3(edge_x, 0.105, 0), Color(0.78, 0.76, 0.65))
    for z in range(-96, 102, 8):
        _box(self, Vector3(0.22, 0.03, 3.2), Vector3(0, 0.1, z), Color(0.92, 0.88, 0.68))

func _make_buildings() -> void:
    _building(Vector3(-16, 0, 7), Vector3(12, 6, 10), Color(0.72, 0.55, 0.35), "خانه")
    _make_house_door()
    _make_home_interior()
    _building(Vector3(17, 0, -8), Vector3(11, 5, 9), Color(0.72, 0.68, 0.48), "فروشگاه")
    _building(Vector3(-19, 0, -13), Vector3(15, 5, 12), Color(0.42, 0.44, 0.46), "گاراژ")
    # Separate second home in the town district.
    _building(Vector3(49, 0, 23), Vector3(13, 6, 11), Color(0.68, 0.48, 0.34), "خانه شهر")
    _make_house_exterior(Vector3(-16, 0, 7), Vector3(12, 6, 10), Color(0.72, 0.55, 0.35), false)
    _make_house_exterior(Vector3(49, 0, 23), Vector3(13, 6, 11), Color(0.68, 0.48, 0.34), true)
    _make_city_supermarket()
    _box(self, Vector3(2.0, 2.5, 0.16), Vector3(49, 1.25, 28.58), Color(0.20, 0.32, 0.48))
    _box(self, Vector3(1.6, 1.2, 0.12), Vector3(45.2, 3.2, 28.58), Color(0.35, 0.68, 0.82))
    _box(self, Vector3(1.6, 1.2, 0.12), Vector3(52.8, 3.2, 28.58), Color(0.35, 0.68, 0.82))
    _box(self, Vector3(2, 2.4, 0.15), Vector3(17, 1.2, -3.4), Color(0.18, 0.38, 0.22))
    _make_garage_details()
    _make_garage_interior()
    _make_garage_polish()

func _add_furniture_collision(size: Vector3, pos: Vector3) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _detail_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, roughness := 0.72, metallic := 0.0) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    item.mesh = mesh
    item.position = pos
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.roughness = roughness
    mat.metallic = metallic
    item.material_override = mat
    parent.add_child(item)
    return item

func _make_house_exterior(pos: Vector3, size: Vector3, wall_color: Color, city_style: bool) -> void:
    # Low-cost architectural details: trim, shutters, steps, porch and chimney.
    var front_z := pos.z + size.z * 0.5
    var trim := Color(0.91, 0.83, 0.66) if not city_style else Color(0.82, 0.85, 0.82)
    var wood := Color(0.25, 0.13, 0.075) if not city_style else Color(0.19, 0.24, 0.27)
    var glass := Color(0.10, 0.29, 0.38) if not city_style else Color(0.13, 0.34, 0.43)

    # Continuous foundation and upper wall bands make the facade less box-like.
    _detail_box(self, Vector3(size.x + 0.18, 0.22, 0.18), Vector3(pos.x, 0.42, front_z + 0.12), wall_color.darkened(0.28))
    _detail_box(self, Vector3(size.x + 0.18, 0.16, 0.18), Vector3(pos.x, size.y - 0.18, front_z + 0.12), trim)
    _detail_box(self, Vector3(size.x + 1.15, 0.18, size.z + 1.35), Vector3(pos.x, size.y + 0.08, pos.z), trim.darkened(0.12))

    # Detailed windows with inner panes, crossbars, sills and wooden shutters.
    for side in [-1.0, 1.0]:
        var wx: float = pos.x + side * size.x * 0.29
        var wy := size.y * 0.58
        _detail_box(self, Vector3(2.28, 1.82, 0.13), Vector3(wx, wy, front_z + 0.16), trim, 0.82)
        _detail_box(self, Vector3(2.02, 1.55, 0.08), Vector3(wx, wy, front_z + 0.24), glass, 0.22, 0.12)
        _detail_box(self, Vector3(0.075, 1.52, 0.07), Vector3(wx, wy, front_z + 0.30), trim, 0.8)
        _detail_box(self, Vector3(1.98, 0.075, 0.07), Vector3(wx, wy, front_z + 0.30), trim, 0.8)
        _detail_box(self, Vector3(2.48, 0.16, 0.38), Vector3(wx, wy - 0.98, front_z + 0.26), trim, 0.82)
        for shutter_side in [-1.0, 1.0]:
            var sx: float = wx + shutter_side * 1.30
            _detail_box(self, Vector3(0.38, 1.55, 0.12), Vector3(sx, wy, front_z + 0.20), wood, 0.9)
            for slat in range(4):
                _detail_box(self, Vector3(0.30, 0.045, 0.035), Vector3(sx, wy - 0.52 + float(slat) * 0.34, front_z + 0.28), trim.darkened(0.18), 0.9)

    # Front entrance landing, two broad steps and porch supports.
    _detail_box(self, Vector3(3.1, 0.22, 1.10), Vector3(pos.x, 0.20, front_z + 0.68), Color(0.48, 0.45, 0.39), 0.95)
    _detail_box(self, Vector3(2.65, 0.18, 0.62), Vector3(pos.x, 0.10, front_z + 1.38), Color(0.58, 0.54, 0.46), 0.95)
    for px in [-1.55, 1.55]:
        _detail_box(self, Vector3(0.18, 2.55, 0.18), Vector3(pos.x + px, 1.35, front_z + 0.52), trim, 0.85)
    _detail_box(self, Vector3(3.65, 0.16, 1.15), Vector3(pos.x, 2.72, front_z + 0.52), wood, 0.88)
    _detail_box(self, Vector3(3.75, 0.12, 1.25), Vector3(pos.x, 2.82, front_z + 0.52), trim, 0.85)

    # Small porch lights and house number plates.
    for px in [-2.55, 2.55]:
        _detail_box(self, Vector3(0.34, 0.42, 0.18), Vector3(pos.x + px, 2.55, front_z + 0.22), wood, 0.5, 0.1)
        var lamp_glass := _detail_box(self, Vector3(0.20, 0.25, 0.10), Vector3(pos.x + px, 2.55, front_z + 0.34), Color(1.0, 0.72, 0.32), 0.25)
        var glow := StandardMaterial3D.new()

        glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        glow.albedo_color = Color(1.0, 0.72, 0.32)
        glow.emission_enabled = true
        glow.emission = Color(1.0, 0.48, 0.12)
        glow.emission_energy_multiplier = 0.35
        lamp_glass.material_override = glow
    _detail_box(self, Vector3(0.72, 0.38, 0.07), Vector3(pos.x + 1.25, 2.15, front_z + 0.22), wood, 0.8)
    _detail_box(self, Vector3(0.58, 0.24, 0.035), Vector3(pos.x + 1.25, 2.15, front_z + 0.27), trim, 0.8)

    # Chimney with a cap and a few brick courses.
    var chimney_x := pos.x - size.x * 0.30
    _detail_box(self, Vector3(0.95, 2.35, 0.95), Vector3(chimney_x, size.y + 1.25, pos.z - 1.4), Color(0.42, 0.20, 0.14), 0.95)
    _detail_box(self, Vector3(1.18, 0.18, 1.18), Vector3(chimney_x, size.y + 2.42, pos.z - 1.4), Color(0.25, 0.20, 0.18), 0.9)
    for brick_y in [size.y + 0.55, size.y + 1.05, size.y + 1.55]:
        _detail_box(self, Vector3(1.0, 0.055, 0.98), Vector3(chimney_x, brick_y, pos.z - 1.4), Color(0.55, 0.27, 0.18), 0.95)

    # Side-wall windows add detail when walking around the house.
    for side in [-1.0, 1.0]:
        var side_x: float = pos.x + side * (size.x * 0.5 + 0.17)
        _detail_box(self, Vector3(0.12, 1.35, 1.85), Vector3(side_x, 3.0, pos.z - 0.2), trim, 0.82)
        _detail_box(self, Vector3(0.08, 1.12, 1.60), Vector3(side_x + side * 0.06, 3.0, pos.z - 0.2), glass, 0.22, 0.1)
        _detail_box(self, Vector3(0.16, 0.12, 2.0), Vector3(side_x + side * 0.08, 2.28, pos.z - 0.2), trim, 0.82)

func _make_house_door() -> void:
    # Hinged entrance door: both the visible panel and collision rotate together.
    house_door = Node3D.new()
    house_door.name = "HouseFrontDoor"
    house_door.position = Vector3(-16.88, 0.0, 12.10)
    add_child(house_door)
    var body := StaticBody3D.new()
    body.position = Vector3(0.675, 1.28, 0.0)
    house_door.add_child(body)
    var panel := MeshInstance3D.new()
    var panel_mesh := BoxMesh.new()
    panel_mesh.size = Vector3(1.35, 2.55, 0.12)
    panel.mesh = panel_mesh
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(0.20, 0.105, 0.055)
    mat.roughness = 0.82
    panel.material_override = mat
    body.add_child(panel)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.35, 2.55, 0.12)
    collision.shape = shape
    body.add_child(collision)
    var handle := MeshInstance3D.new()
    var handle_mesh := SphereMesh.new()
    handle_mesh.radius = 0.07
    handle_mesh.height = 0.14
    handle.mesh = handle_mesh
    handle.position = Vector3(0.48, 0.0, 0.09)
    var handle_mat := StandardMaterial3D.new()

    handle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    handle_mat.albedo_color = Color(0.82, 0.65, 0.25)
    handle_mat.metallic = 0.7
    handle.material_override = handle_mat
    body.add_child(handle)

func toggle_house_door() -> void:
    if house_door == null:
        return
    house_door_open = not house_door_open
    house_door.rotation_degrees.y = -95.0 if house_door_open else 0.0
    show_message("در خانه باز شد." if house_door_open else "در خانه بسته شد.")

func _make_home_interior() -> void:
    # Simple, low-cost furniture makes the starting house feel lived in.
    _detail_box(self, Vector3(2.8, 0.32, 3.8), Vector3(-19.0, 0.62, 4.2), Color(0.28, 0.16, 0.09))
    _detail_box(self, Vector3(2.65, 0.38, 3.65), Vector3(-19.0, 0.96, 4.2), Color(0.72, 0.66, 0.54))
    _detail_box(self, Vector3(2.45, 0.14, 2.1), Vector3(-19.0, 1.22, 4.75), Color(0.55, 0.12, 0.10))
    _detail_box(self, Vector3(1.0, 0.18, 0.72), Vector3(-19.0, 1.25, 2.72), Color(0.88, 0.82, 0.68))
    _add_furniture_collision(Vector3(2.8, 1.0, 3.8), Vector3(-19.0, 0.72, 4.2))
    _detail_box(self, Vector3(1.5, 0.12, 0.9), Vector3(-12.2, 0.92, 4.0), Color(0.34, 0.20, 0.12))
    for leg_x in [-12.8, -11.6]:
        for leg_z in [3.65, 4.35]:
            _detail_box(self, Vector3(0.12, 0.85, 0.12), Vector3(leg_x, 0.48, leg_z), Color(0.24, 0.14, 0.08))
    _add_furniture_collision(Vector3(1.5, 0.95, 0.9), Vector3(-12.2, 0.92, 4.0))
    _detail_box(self, Vector3(1.35, 1.65, 0.55), Vector3(-11.1, 1.2, 8.3), Color(0.32, 0.20, 0.13))
    _detail_box(self, Vector3(1.4, 0.10, 0.12), Vector3(-11.1, 1.75, 8.0), Color(0.52, 0.34, 0.20))
    # Persian-style living-room carpet: a single base with a few flat decorative strips.
    _detail_box(self, Vector3(6.8, 0.035, 4.8), Vector3(-16.0, 0.39, 8.0), Color(0.42, 0.12, 0.10), 0.98)
    _detail_box(self, Vector3(6.56, 0.012, 0.07), Vector3(-16.0, 0.414, 5.66), Color(0.88, 0.68, 0.34), 0.98)
    _detail_box(self, Vector3(6.56, 0.012, 0.07), Vector3(-16.0, 0.414, 10.34), Color(0.88, 0.68, 0.34), 0.98)
    _detail_box(self, Vector3(0.07, 0.012, 4.66), Vector3(-19.36, 0.414, 8.0), Color(0.88, 0.68, 0.34), 0.98)
    _detail_box(self, Vector3(0.07, 0.012, 4.66), Vector3(-12.64, 0.414, 8.0), Color(0.88, 0.68, 0.34), 0.98)
    _detail_box(self, Vector3(0.12, 0.014, 3.2), Vector3(-16.0, 0.416, 8.0), Color(0.90, 0.72, 0.42), 0.98)
    _detail_box(self, Vector3(2.2, 0.014, 0.12), Vector3(-16.0, 0.416, 8.0), Color(0.90, 0.72, 0.42), 0.98)
    # Extra lived-in details: kitchen, storage, seating and wall decorations.
    _detail_box(self, Vector3(1.15, 2.15, 0.95), Vector3(-11.0, 1.38, 6.0), Color(0.68, 0.70, 0.66), 0.48)
    _detail_box(self, Vector3(1.18, 0.12, 0.98), Vector3(-11.0, 2.50, 6.0), Color(0.78, 0.78, 0.72), 0.35)
    _add_furniture_collision(Vector3(1.15, 2.15, 0.95), Vector3(-11.0, 1.38, 6.0))
    _detail_box(self, Vector3(1.8, 0.18, 0.85), Vector3(-13.0, 1.05, 9.5), Color(0.30, 0.18, 0.12))
    _detail_box(self, Vector3(1.8, 0.62, 0.22), Vector3(-13.0, 1.42, 9.83), Color(0.48, 0.25, 0.17))
    for x in [-13.65, -12.35]:
        _detail_box(self, Vector3(0.14, 0.62, 0.72), Vector3(x, 0.72, 9.5), Color(0.25, 0.14, 0.09))
    _add_furniture_collision(Vector3(1.8, 1.0, 0.85), Vector3(-13.0, 1.05, 9.5))
    _detail_box(self, Vector3(2.0, 0.12, 0.35), Vector3(-15.0, 2.55, 2.35), Color(0.30, 0.18, 0.11))
    for x in [-15.75, -15.0, -14.25]:
        _detail_box(self, Vector3(0.48, 0.42, 0.22), Vector3(x, 2.82, 2.35), Color(0.55, 0.34, 0.18))
    _detail_box(self, Vector3(0.9, 0.12, 0.08), Vector3(-12.3, 2.75, 8.7), Color(0.35, 0.22, 0.14))
    _detail_box(self, Vector3(0.72, 0.52, 0.10), Vector3(-12.3, 3.05, 8.7), Color(0.18, 0.34, 0.42))
    _detail_box(self, Vector3(0.12, 0.12, 0.12), Vector3(-12.3, 3.05, 8.62), Color(0.82, 0.68, 0.35))
    _detail_box(self, Vector3(0.55, 0.08, 0.35), Vector3(-14.7, 1.15, 5.0), Color(0.62, 0.18, 0.12))
    var bulb := _detail_sphere(self, 0.12, 0.24, Vector3(-16.0, 5.25, 7.0), Color(1.0, 0.88, 0.62))
    var bulb_material := StandardMaterial3D.new()

    bulb_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    bulb_material.albedo_color = Color(1.0, 0.88, 0.62)
    bulb_material.emission_enabled = true
    bulb_material.emission = Color(1.0, 0.72, 0.35)
    bulb_material.emission_energy_multiplier = 0.8
    bulb.material_override = bulb_material

func _building(pos: Vector3, size: Vector3, color: Color, kind: String) -> void:
    if kind == "خانه":
        # Build a walkable house shell instead of a solid block.
        _box(self, Vector3(size.x, 0.3, size.z), pos + Vector3(0, 0.15, 0), color.darkened(0.18))
        _box(self, Vector3(0.3, size.y, size.z), pos + Vector3(-size.x * 0.5 + 0.15, size.y * 0.5, 0), color)
        _box(self, Vector3(0.3, size.y, size.z), pos + Vector3(size.x * 0.5 - 0.15, size.y * 0.5, 0), color)
        _box(self, Vector3(size.x, size.y, 0.3), pos + Vector3(0, size.y * 0.5, -size.z * 0.5 + 0.15), color)
        # Leave a centered opening in the front wall for the entrance.
        var side_width := (size.x - 1.8) * 0.5
        _box(self, Vector3(side_width, size.y, 0.3), pos + Vector3(-(1.8 + side_width) * 0.5, size.y * 0.5, size.z * 0.5 - 0.15), color)
        _box(self, Vector3(side_width, size.y, 0.3), pos + Vector3((1.8 + side_width) * 0.5, size.y * 0.5, size.z * 0.5 - 0.15), color)
    elif kind == "گاراژ":
        # Walkable garage shell with two wide vehicle bays in the front wall.
        _box(self, Vector3(size.x, 0.3, size.z), pos + Vector3(0, 0.15, 0), color.darkened(0.18))
        _box(self, Vector3(0.3, size.y, size.z), pos + Vector3(-size.x * 0.5 + 0.15, size.y * 0.5, 0), color)
        _box(self, Vector3(0.3, size.y, size.z), pos + Vector3(size.x * 0.5 - 0.15, size.y * 0.5, 0), color)
        _box(self, Vector3(size.x, size.y, 0.3), pos + Vector3(0, size.y * 0.5, -size.z * 0.5 + 0.15), color)
        var bay_width := 4.5
        var pillar_width := size.x - bay_width * 2.0 - 0.6
        var front_z := size.z * 0.5 - 0.15
        _box(self, Vector3(0.3, size.y, 0.3), pos + Vector3(-size.x * 0.5 + 0.15, size.y * 0.5, front_z), color)
        _box(self, Vector3(pillar_width, size.y, 0.3), pos + Vector3(0, size.y * 0.5, front_z), color)
        _box(self, Vector3(0.3, size.y, 0.3), pos + Vector3(size.x * 0.5 - 0.15, size.y * 0.5, front_z), color)
    else:
        _box(self, size, pos + Vector3(0, size.y * 0.5, 0), color)
    # Proper symmetrical pitched roof: both panels rise toward a shared ridge.
    # The roof uses only three lightweight box meshes to keep older phones responsive.
    var roof_color := Color(0.22, 0.13, 0.10) if kind != "فروشگاه" else Color(0.16, 0.22, 0.25)
    var roof_run := size.x * 0.5 + 0.30
    var roof_rise := 1.65
    var roof_angle := atan(roof_rise / roof_run)
    var roof_panel_width := sqrt(roof_run * roof_run + roof_rise * roof_rise)
    var roof_a := _detail_box(self, Vector3(roof_panel_width, 0.22, size.z + 1.25), pos + Vector3(-roof_run * 0.5, size.y + roof_rise * 0.5, 0), roof_color, 0.88)
    roof_a.rotation.z = roof_angle
    var roof_b := _detail_box(self, Vector3(roof_panel_width, 0.22, size.z + 1.25), pos + Vector3(roof_run * 0.5, size.y + roof_rise * 0.5, 0), roof_color, 0.88)
    roof_b.rotation.z = -roof_angle
    _detail_box(self, Vector3(0.28, 0.24, size.z + 1.38), pos + Vector3(0, size.y + roof_rise, 0), roof_color.darkened(0.12), 0.86)

    # Front door, windows and simple frames add scale and recognizable detail.
    var front_z := pos.z + size.z * 0.5 + 0.10
    if kind != "خانه":
        _detail_box(self, Vector3(1.35, 2.55, 0.12), pos + Vector3(0, 1.28, size.z * 0.5 + 0.10), Color(0.20, 0.105, 0.055), 0.82)
    _detail_box(self, Vector3(0.10, 0.12, 0.06), pos + Vector3(0.42, 1.25, size.z * 0.5 + 0.18), Color(0.78, 0.62, 0.25), 0.35, 0.55)
    for wx in [-size.x * 0.29, size.x * 0.29]:
        _detail_box(self, Vector3(2.15, 1.65, 0.10), pos + Vector3(wx, size.y * 0.58, size.z * 0.5 + 0.11), Color(0.12, 0.25, 0.31), 0.22, 0.12)
        _detail_box(self, Vector3(2.30, 0.12, 0.08), pos + Vector3(wx, size.y * 0.58, front_z + 0.06), Color(0.86, 0.82, 0.68), 0.8)
        _detail_box(self, Vector3(0.12, 1.78, 0.08), pos + Vector3(wx, size.y * 0.58, front_z + 0.06), Color(0.86, 0.82, 0.68), 0.8)
    _detail_box(self, Vector3(size.x + 1.1, 0.16, 0.28), pos + Vector3(0, 0.12, size.z * 0.5 + 0.14), Color(0.55, 0.48, 0.37), 0.9)


func _make_garage_details() -> void:
    for door_x in [-22.7, -15.3]:
        # Keep both garage bays visibly open so the personal car can be driven inside.
        _detail_box(self, Vector3(0.12, 3.65, 0.20), Vector3(door_x - 2.32, 1.82, -6.78), Color(0.68, 0.65, 0.56))
        _detail_box(self, Vector3(0.12, 3.65, 0.20), Vector3(door_x + 2.32, 1.82, -6.78), Color(0.68, 0.65, 0.56))
        _detail_box(self, Vector3(4.75, 0.14, 0.22), Vector3(door_x, 3.68, -6.78), Color(0.68, 0.65, 0.56))
    _detail_box(self, Vector3(5.2, 0.72, 0.16), Vector3(-19, 4.55, -6.78), Color(0.08, 0.12, 0.13), 0.48, 0.1)
    var sign_label := Label3D.new()
    sign_label.text = "تعمیرگاه حاجی آچار"
    sign_label.position = Vector3(-19, 4.43, -6.66)
    sign_label.font_size = 64
    sign_label.pixel_size = 0.012
    sign_label.modulate = Color(1.0, 0.72, 0.25)
    add_child(sign_label)
    for x in [-24.0, -14.0]:
        _detail_box(self, Vector3(0.75, 0.16, 0.34), Vector3(x, 4.25, -6.72), Color(0.95, 0.73, 0.36), 0.25)
    _detail_box(self, Vector3(3.4, 0.18, 0.9), Vector3(-29.0, 1.05, -10.0), Color(0.34, 0.22, 0.12))
    for x in [-30.3, -27.7]:
        _detail_box(self, Vector3(0.16, 1.0, 0.16), Vector3(x, 0.52, -10.0), Color(0.18, 0.18, 0.17), 0.65, 0.25)
    for n in range(3):
        var tire := MeshInstance3D.new()
        var tire_mesh := TorusMesh.new()
        tire_mesh.inner_radius = 0.28
        tire_mesh.outer_radius = 0.43
        tire_mesh.rings = 8
        tire_mesh.ring_segments = 16
        tire.mesh = tire_mesh
        tire.position = Vector3(-29.0, 0.52 + float(n) * 0.28, -9.25)
        tire.rotation_degrees.x = 90
        var tire_mat := StandardMaterial3D.new()

        tire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        tire_mat.albedo_color = Color(0.045, 0.05, 0.052)
        tire_mat.roughness = 0.96
        tire.material_override = tire_mat
        add_child(tire)

func _make_garage_polish() -> void:
    # Compact workshop props: red rolling tool chest, engine stand, safety gear and service signs.
    var red := Color(0.68, 0.12, 0.08)
    var dark := Color(0.12, 0.14, 0.16)
    var steel := Color(0.42, 0.46, 0.48)
    var yellow := Color(0.95, 0.68, 0.12)

    # Rolling tool cabinet along the right wall, outside the vehicle lane.
    _detail_box(self, Vector3(1.05, 1.15, 0.72), Vector3(-12.15, 0.92, -11.0), red)
    for y in [0.62, 0.94, 1.26]:
        _detail_box(self, Vector3(0.88, 0.045, 0.035), Vector3(-12.15, y, -10.62), dark)
        _detail_box(self, Vector3(0.18, 0.055, 0.06), Vector3(-12.15, y, -10.57), steel)
    for x in [-12.52, -11.78]:
        var wheel := MeshInstance3D.new()
        var wheel_mesh := CylinderMesh.new()
        wheel_mesh.top_radius = 0.11
        wheel_mesh.bottom_radius = 0.11
        wheel_mesh.height = 0.08
        wheel.mesh = wheel_mesh
        wheel.position = Vector3(x, 0.18, -10.78)
        wheel.rotation_degrees.z = 90
        wheel.material_override = _make_simple_material(dark)
        add_child(wheel)

    # Engine block on a stand beside the tool chest.
    _detail_box(self, Vector3(0.95, 0.78, 0.72), Vector3(-14.1, 1.15, -16.3), steel, 0.5, 0.35)
    _detail_box(self, Vector3(1.12, 0.12, 0.82), Vector3(-14.1, 0.68, -16.3), dark, 0.55, 0.25)
    for x in [-14.45, -13.75]:
        _detail_box(self, Vector3(0.10, 0.88, 0.10), Vector3(x, 0.38, -16.3), dark)

    # Wall-mounted safety cabinet and fire extinguisher.
    _detail_box(self, Vector3(0.72, 0.92, 0.16), Vector3(-12.05, 2.55, -18.35), Color(0.84, 0.82, 0.72))
    _detail_box(self, Vector3(0.52, 0.70, 0.10), Vector3(-12.05, 2.55, -18.24), red)
    _detail_box(self, Vector3(0.22, 0.68, 0.22), Vector3(-26.1, 0.62, -10.2), red)
    _detail_box(self, Vector3(0.28, 0.10, 0.26), Vector3(-26.1, 1.0, -10.2), dark)

    # Yellow-and-black safety stripe at the edge of the service area.
    for i in range(8):
        _detail_box(self, Vector3(0.32, 0.035, 0.12), Vector3(-23.8 + float(i) * 0.62, 0.34, -8.35), yellow if i % 2 == 0 else dark)

    # Large service clock and workshop wall plaque.
    var clock := MeshInstance3D.new()
    var clock_mesh := CylinderMesh.new()
    clock_mesh.top_radius = 0.48
    clock_mesh.bottom_radius = 0.48
    clock_mesh.height = 0.10
    clock.mesh = clock_mesh
    clock.position = Vector3(-15.0, 3.35, -18.45)
    clock.rotation_degrees.x = 90
    clock.material_override = _make_simple_material(Color(0.92, 0.88, 0.72))
    add_child(clock)
    _detail_box(self, Vector3(2.4, 0.42, 0.12), Vector3(-19.0, 3.45, -18.42), Color(0.10, 0.16, 0.18))
    var plaque := Label3D.new()
    plaque.text = "تعمیر، تنظیم، سرویس"
    plaque.position = Vector3(-19.0, 3.42, -18.30)
    plaque.font_size = 34
    plaque.pixel_size = 0.012
    plaque.modulate = Color(1.0, 0.82, 0.42)
    add_child(plaque)

func _make_simple_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()

    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = color
    material.roughness = 0.78
    return material

func _make_garage_interior() -> void:
    # Detailed, walkable repair workshop: keep the central vehicle bay clear.
    var floor_mark := StandardMaterial3D.new()

    floor_mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    floor_mark.albedo_color = Color(0.88, 0.62, 0.12)
    floor_mark.roughness = 0.8
    for x in [-24.5, -13.5]:
        _detail_box(self, Vector3(0.12, 0.025, 8.6), Vector3(x, 0.325, -13.0), Color(0.92, 0.66, 0.12))
    for z in [-17.2, -8.8]:
        _detail_box(self, Vector3(11.0, 0.025, 0.12), Vector3(-19.0, 0.325, z), Color(0.92, 0.66, 0.12))

    # Long workbench and pegboard on the rear wall.
    _detail_box(self, Vector3(6.2, 0.18, 0.9), Vector3(-19.0, 1.05, -17.7), Color(0.34, 0.20, 0.11))
    for x in [-21.7, -19.0, -16.3]:
        _detail_box(self, Vector3(0.14, 1.0, 0.14), Vector3(x, 0.52, -17.7), Color(0.18, 0.17, 0.16))
    _detail_box(self, Vector3(6.0, 1.5, 0.12), Vector3(-19.0, 2.45, -18.72), Color(0.34, 0.38, 0.39))
    for x in range(-21, -16):
        _detail_box(self, Vector3(0.045, 1.25, 0.05), Vector3(float(x), 2.45, -18.62), Color(0.18, 0.20, 0.21))
    # Clearly visible tool silhouettes and storage bins.
    for i in range(5):
        var tool_color := Color(0.78, 0.72, 0.55) if i % 2 == 0 else Color(0.68, 0.18, 0.10)
        _detail_box(self, Vector3(0.12, 0.72, 0.10), Vector3(-21.0 + float(i) * 0.85, 2.48, -18.52), tool_color)
        _detail_box(self, Vector3(0.34, 0.10, 0.10), Vector3(-21.11 + float(i) * 0.85, 2.75, -18.52), tool_color)
    for x in [-21.2, -19.0, -16.8]:
        _detail_box(self, Vector3(0.85, 0.55, 0.65), Vector3(x, 0.68, -17.0), Color(0.18, 0.30, 0.48))
        _detail_box(self, Vector3(0.88, 0.08, 0.68), Vector3(x, 1.0, -17.0), Color(0.72, 0.18, 0.10))

    # Side shelving, spare parts and labeled cabinets.
    for y in [0.85, 1.75, 2.65]:
        _detail_box(self, Vector3(0.18, 0.10, 5.2), Vector3(-26.0, y, -13.0), Color(0.40, 0.25, 0.13))
    for z in [-15.0, -13.4, -11.8]:
        _detail_box(self, Vector3(0.85, 0.62, 0.75), Vector3(-25.65, 1.25, z), Color(0.20, 0.34, 0.52))
        _detail_box(self, Vector3(0.62, 0.38, 0.58), Vector3(-25.65, 2.15, z), Color(0.68, 0.22, 0.12))
    _detail_box(self, Vector3(0.9, 2.0, 0.8), Vector3(-12.2, 1.35, -16.7), Color(0.18, 0.22, 0.25))
    _detail_box(self, Vector3(0.96, 0.12, 0.86), Vector3(-12.2, 2.42, -16.7), Color(0.82, 0.58, 0.12))
    for z in [-14.8, -13.3]:
        var tire := MeshInstance3D.new()
        var tire_mesh := TorusMesh.new()
        tire_mesh.inner_radius = 0.27
        tire_mesh.outer_radius = 0.42
        tire_mesh.rings = 8
        tire_mesh.ring_segments = 16
        tire.mesh = tire_mesh
        tire.position = Vector3(-12.2, 0.48, z)
        tire.rotation_degrees.x = 90
        var tire_mat := StandardMaterial3D.new()

        tire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        tire_mat.albedo_color = Color(0.045, 0.05, 0.055)
        tire.material_override = tire_mat
        add_child(tire)

    # Oil drums, jack and a compact engine display near the wall, not in the driving lane.
    for x in [-23.8, -22.7]:
        var drum := MeshInstance3D.new()
        var drum_mesh := CylinderMesh.new()
        drum_mesh.top_radius = 0.32
        drum_mesh.bottom_radius = 0.32
        drum_mesh.height = 0.9
        drum.mesh = drum_mesh
        drum.position = Vector3(x, 0.45, -8.8)
        var drum_mat := StandardMaterial3D.new()

        drum_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        drum_mat.albedo_color = Color(0.62, 0.12, 0.08) if x < -23.0 else Color(0.16, 0.32, 0.52)
        drum.material_override = drum_mat
        add_child(drum)
    _detail_box(self, Vector3(1.0, 0.16, 0.65), Vector3(-15.0, 0.18, -9.0), Color(0.18, 0.18, 0.17))
    _detail_box(self, Vector3(0.16, 0.8, 0.16), Vector3(-15.0, 0.58, -9.0), Color(0.72, 0.18, 0.10))
    _detail_box(self, Vector3(0.9, 0.48, 0.55), Vector3(-15.0, 1.18, -9.0), Color(0.36, 0.38, 0.40), 0.55, 0.25)

    # Ceiling strip lights make the interior readable.
    for x in [-23.0, -19.0, -15.0]:
        var lamp := _detail_box(self, Vector3(2.0, 0.10, 0.35), Vector3(x, 4.55, -13.0), Color(1.0, 0.88, 0.58))
        var lamp_mat := StandardMaterial3D.new()

        lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        lamp_mat.albedo_color = Color(1.0, 0.88, 0.58)
        lamp_mat.emission_enabled = true
        lamp_mat.emission = Color(1.0, 0.72, 0.34)
        lamp_mat.emission_energy_multiplier = 0.55
        lamp.material_override = lamp_mat


func _make_interactables() -> void:
    _add_interactable("shop", Vector3(17, 0, -2))
    _add_interactable("home", Vector3(-16, 0, 5.0))
    _add_interactable("house_door", Vector3(-16, 0, 12.2))
    _add_interactable("city_home", Vector3(49, 0, 29))
    _add_interactable("shop", Vector3(49, 0, 8.0))
    _add_interactable("work", Vector3(2, 0, 18))
    _add_interactable("job_delivery_drop", Vector3(20, 0, -4))
    _add_interactable("job_taxi_drop", Vector3(55, 0, 28))
    _add_interactable("job_repair_drop", Vector3(-24, 0, -5))
    _add_interactable("car_dealer", Vector3(43, 0, -12))
    _add_interactable("weather", Vector3(7, 0, 20))
    _add_interactable("gas_station", Vector3(25, 0, 29))
    _add_interactable("mechanic", Vector3(-19, 0, -5))
    _add_interactable("story_start", Vector3(-10, 0, 15))
    _add_interactable("corn_pickup", Vector3(-26, 0, -8))
    _add_interactable("corn_drop", Vector3(-21, 0, -8))
    _add_interactable("chicken_boss", Vector3(-19, 0, -10))
    _add_interactable("story", Vector3(8, 0, 15))
    _add_interactable("story", Vector3(20, 0, -1))
    _add_interactable("story", Vector3(35, 0, 8))

func _make_story_points() -> void:
    # A visible low-cost sign marks the garage entrance and gives the player a clear landmark.
    _detail_box(self, Vector3(5.8, 0.18, 0.18), Vector3(-19.0, 4.02, -6.70), Color(0.12, 0.16, 0.17), 0.6)
    var garage_note := Label3D.new()
    garage_note.text = "تعمیرگاه حاجی آچار"
    garage_note.position = Vector3(-19.0, 4.08, -6.58)
    garage_note.font_size = 42
    garage_note.pixel_size = 0.014
    garage_note.modulate = Color(1.0, 0.82, 0.42)
    add_child(garage_note)

func talk_to_mechanic() -> void:
    if chicken_story_stage < 5:
        show_character_dialogue("حاجی آچار: اول اون مرغ مدیرعامل رو از تعمیرگاه بیرون کن؛ بعد می‌رسیم به ماشین!")
        return
    match story_step:
        0:
            show_character_dialogue("حاجی آچار: به‌به! صاحب ماشین افسانه‌ای رسید! این ماشین رو که دیدم، اول فکر کردم یخچال فریزرِ چرخ‌دارِ عموته! برو از همسایه آچار بگیر؛ فقط نگو من فرستادمت، هنوز بابت پنچرگیری دوچرخه‌ش قسط می‌دم!")
            story_step = 1
        2:
            show_character_dialogue("حاجی آچار: آچار رو آوردی؟! پس مرغ هنوز بازداشتت نکرده! حالا برو کنار ماشین و دکمه روشن‌کردن موتور رو امتحان کن. اگه روشن نشد، بهش بگو بیمه‌ش رو تمدید کردم؛ شاید دلش نرم شد!")
            story_step = 3
        4:
            show_character_dialogue("حاجی آچار: گزارش رسیده مرغ همسایه با آچار آچارکشی کرده و گفته از امروز مدیرعامل تعمیرگاهه! من استعفا نمی‌دم؛ فقط از ترس رفتم پشت بشکه قایم شدم!")
            story_step = 5
        6:
            show_character_dialogue("حاجی آچار: صدای موتور رو شنیدم! یا ماشین روشن شد یا یه گربه توی اگزوز گیر کرده! برو به همسایه خبر بده؛ اون گوشش از بوق ماشین هم قوی‌تره.")
            story_step = 7
        8:
            show_character_dialogue("حاجی آچار: پرونده آچار گمشده بسته شد! ولی حالا یک مشکل بزرگ‌تر داریم: مرغ اتحادیه زده و می‌خواد حقوقش رو نقدی بگیره. برو با همسایه حرف بزن؛ من با مرغ مذاکره نمی‌کنم، نوکش خیلی قویه!")
            story_step = 9
        10:
            show_character_dialogue("حاجی آچار: همسایه گفته مرغ فقط با ذرت درجه‌یک راضی می‌شه؟! این دیگه تعمیرگاه نیست، رستوران پنج‌ستاره‌ست! برو یه کار روزانه انجام بده تا پولت بیشتر بشه.")
            story_step = 11
        12:
            show_character_dialogue("حاجی آچار: پول جمع کردی؟ عالیه! حالا می‌تونیم قطعات ماشین رو بررسی کنیم. البته اگه مرغ قبل از ما قطعات رو به‌عنوان لانه رزرو نکرده باشه!")
            story_step = 13
        14:
            show_character_dialogue("حاجی آچار: قهرمان! تو از پس ماشین، همسایه و مرغ بر اومدی!\nهمسایه: پس حالا حقوق من چی؟\nحاجی آچار: اول حقوق مرغ رو بدیم؛ اون حداقل هر روز تخم‌مرغ تحویل می‌ده، تو فقط قبض میاری!")
            story_step = 15
            _finish_story()
        _:
            show_character_dialogue("حاجی آچار: من امروز مرخصی‌ام؛ دارم به مرغ شکایت می‌کنم که چرا آچارم رو بیمه نکرده! برو توی دهکده بگرد، شاید ماجرای تازه‌ای پیدا کردی.")

func talk_to_villager() -> void:
    match story_step:
        0:
            show_character_dialogue("همسایه: دنبال آچاری؟ مرغ بردتش! از وقتی ماشینت یه عطسه کرده، مرغ فکر می‌کنه راننده تاکسیه و جلوی لونه‌ش تاکسی‌متر نصب کرده.")
        1:
            show_character_dialogue("همسایه: حاجی آچار فرستادت؟ بفرما آچار! فقط پسش بیار؛ مرغ دیروز باهاش درِ لونه رو باز کرد و از جوجه‌ها ورودی گرفت!")
            story_step = 2
        3:
            var cars := get_tree().get_nodes_in_group("drivable_car")
            var engine_is_running := false
            for car in cars:
                if car.engine_running:
                    engine_is_running = true
                    break
            if not engine_is_running:
                show_character_dialogue("همسایه: اول برو موتور ماشین رو روشن کن! بهش قول سفر بده؛ ماشین من فقط با وعدهٔ بنزین ارزون روشن می‌شه، البته زود می‌فهمه دروغه!")
                return
            show_character_dialogue("همسایه: صدای موتور اومد؟ فکر کردم زلزله‌ست! آفرین، بالاخره ماشینت از خواب زمستونی بیدار شد!")
            story_step = 4
        5:
            show_character_dialogue("همسایه: مرغ رو دیدی؟ اسمش رو گذاشتیم مهندس جوجه‌مکانیک! دیروز برای تعمیر دوچرخه سه تا تخم‌مرغ فاکتور کرده. برو به حاجی بگو قبل از ورشکستگی جلوشو بگیره!")
            story_step = 6
        7:
            show_character_dialogue("همسایه: صدای ماشینت تا اینجا اومد! من فکر کردم زلزله‌ست، بعد دیدم فقط ماشین تو داره با زندگی خداحافظی می‌کنه. ولی دمت گرم، بالاخره یه صدایی ازش دراومد!")
            story_step = 8
        9:
            show_character_dialogue("همسایه: مرغ گفته حقوقش رو با ذرت می‌خواد و بیمه دندون هم می‌خواد! من گفتم دندون نداری، گفت پس بیمه نوک! برو حاجی رو در جریان بذار.")
            story_step = 10
        11:
            if money <= 120:
                show_character_dialogue("همسایه: هنوز پولی درنیاوردی؟ برو یکی از کارهای روزانهٔ دهکده رو انجام بده؛ منم تا اون موقع رزومه‌ام رو برای مرغداری می‌فرستم!")
                return
            show_character_dialogue("همسایه: کار کردی و پول درآوردی؟ آفرین! مرغ هم رزومه فرستاده شهرداری؛ نوشته متخصص آسفالت و تخم‌مرغ. من دیگه از این روستا استعفا می‌دم!")
            story_step = 12
        13:
            show_character_dialogue("همسایه: قطعات ماشین رو بررسی کردین؟ فقط حواست باشه مرغ قطعه‌ها رو با دونه اشتباه نگیره؛ پارسال شمع ماشین رو قورت داد و سه روز برق‌دار بود!")
            story_step = 14
        _:
            show_character_dialogue("همسایه: من دیگه حرفی ندارم؛ فقط اگه مرغ رو دیدی بهش بگو اجاره لونه رو بده! اینجا همه‌چی شده تعاونی مرغداری.")

func _add_interactable(kind: String, pos: Vector3) -> void:
    var point := Node3D.new()
    point.position = pos
    point.set_meta("kind", kind)
    point.add_to_group("world_interactables")
    var marker_text := ""
    match kind:
        "job_delivery_drop":
            marker_text = "تحویل بسته"
        "job_taxi_drop":
            marker_text = "ایستگاه مسافر"
        "job_repair_drop":
            marker_text = "مشتری تعمیرگاه"
        "car_dealer":
            marker_text = "نمایشگاه خودرو"
    if not marker_text.is_empty():
        var marker := Label3D.new()
        marker.text = marker_text
        marker.position = Vector3(0, 2.4, 0)
        marker.font_size = 42
        marker.pixel_size = 0.012
        marker.modulate = Color(1.0, 0.82, 0.42)
        point.add_child(marker)
    add_child(point)

func _make_trees() -> void:
    for i in range(24):
        var x := float((i * 17) % 70) - 35.0
        var z := float((i * 23) % 90) - 45.0
        if abs(x) < 9:
            continue
        # Keep trees clear of the starting house and yard.
        if x >= -25.0 and x <= -7.0 and z >= -1.0 and z <= 16.0:
            continue
        # Keep the garage interior and driveway free of tree trunks and crowns.
        if x >= -35.0 and x <= -5.0 and z >= -30.0 and z <= 4.0:
            continue
        _box(self, Vector3(0.7, 3.2, 0.7), Vector3(x, 1.6, z), Color(0.28, 0.16, 0.08))
        var crown := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 2.2
        sphere.height = 4.4
        crown.mesh = sphere
        crown.position = Vector3(x, 4.3, z)
        var mat := StandardMaterial3D.new()

        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color(0.12, 0.32, 0.12)
        crown.material_override = mat
        add_child(crown)

func _make_track() -> void:
    _box(self, Vector3(38, 0.1, 5), Vector3(28, 0.02, -24), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(5, 0.1, 28), Vector3(44, 0.02, -10), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(38, 0.1, 5), Vector3(28, 0.02, 4), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(5, 0.1, 28), Vector3(12, 0.02, -10), Color(0.22, 0.22, 0.22))

func _make_street_details() -> void:
    for z in range(-40, 45, 16):
        _box(self, Vector3(0.18, 3.2, 0.18), Vector3(8.2, 1.6, z), Color(0.22, 0.2, 0.16))
        var lamp := MeshInstance3D.new()
        var bulb := SphereMesh.new()
        bulb.radius = 0.22
        bulb.height = 0.44
        lamp.mesh = bulb
        lamp.position = Vector3(8.2, 3.25, z)
        var lamp_mat := StandardMaterial3D.new()

        lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        lamp_mat.albedo_color = Color(1.0, 0.82, 0.48)
        lamp_mat.emission_enabled = true
        lamp_mat.emission = Color(1.0, 0.65, 0.25)
        lamp.material_override = lamp_mat
        add_child(lamp)
    for i in range(8):
        _box(self, Vector3(0.7, 0.7, 0.7), Vector3(22 + i * 2.2, 0.38, -17), Color(0.48, 0.31, 0.16))

func _make_village_details() -> void:
    # A few lightweight props make the village feel lived-in without heavy effects.
    _box(self, Vector3(0.18, 1.5, 0.18), Vector3(8.8, 0.75, -43), Color(0.28, 0.2, 0.12))
    _box(self, Vector3(2.4, 0.85, 0.16), Vector3(8.8, 1.25, -43), Color(0.78, 0.68, 0.42))
    _box(self, Vector3(1.7, 0.08, 0.08), Vector3(8.8, 1.3, -42.89), Color(0.18, 0.28, 0.16))
    # Mailbox beside the house path.
    _box(self, Vector3(0.16, 1.15, 0.16), Vector3(-9.5, 0.58, 12.5), Color(0.24, 0.2, 0.14))
    _box(self, Vector3(0.7, 0.42, 0.48), Vector3(-9.5, 1.28, 12.5), Color(0.12, 0.28, 0.58))
    # Short wooden fence near the farm edge.
    for x in range(-34, -20, 2):
        _box(self, Vector3(0.12, 1.0, 0.12), Vector3(float(x), 0.5, 29), Color(0.32, 0.2, 0.11))
    _box(self, Vector3(14, 0.12, 0.12), Vector3(-27, 0.72, 29), Color(0.38, 0.25, 0.14))
    _box(self, Vector3(14, 0.12, 0.12), Vector3(-27, 0.38, 29), Color(0.38, 0.25, 0.14))
    # A bench and two low crates outside the shop.
    _box(self, Vector3(2.0, 0.18, 0.55), Vector3(23, 0.72, -3), Color(0.38, 0.22, 0.12))
    for x in [22.2, 23.8]:
        _box(self, Vector3(0.14, 0.7, 0.14), Vector3(x, 0.35, -3), Color(0.25, 0.16, 0.1))
    _box(self, Vector3(0.8, 0.75, 0.8), Vector3(23, 0.38, -1.7), Color(0.55, 0.34, 0.17))

    # Spare-parts storage beside the garage.
    _box(self, Vector3(4.2, 2.4, 1.0), Vector3(-28.5, 1.2, -13.8), Color(0.30, 0.22, 0.14))
    _box(self, Vector3(4.35, 0.14, 1.1), Vector3(-28.5, 2.45, -13.8), Color(0.22, 0.15, 0.10))
    for shelf_y in [0.85, 1.65]:
        _box(self, Vector3(4.0, 0.10, 0.9), Vector3(-28.5, shelf_y, -13.15), Color(0.42, 0.28, 0.16))
    # Boxes and visible spare parts on the shelves.
    _box(self, Vector3(0.75, 0.55, 0.65), Vector3(-29.8, 1.15, -13.15), Color(0.18, 0.32, 0.58))
    _box(self, Vector3(0.65, 0.45, 0.55), Vector3(-28.7, 1.10, -13.15), Color(0.62, 0.16, 0.10))
    _box(self, Vector3(0.85, 0.38, 0.55), Vector3(-27.4, 1.13, -13.15), Color(0.24, 0.25, 0.26))
    _box(self, Vector3(0.55, 0.45, 0.55), Vector3(-29.5, 1.95, -13.15), Color(0.68, 0.58, 0.22))
    _box(self, Vector3(0.7, 0.35, 0.55), Vector3(-28.2, 1.90, -13.15), Color(0.16, 0.38, 0.22))

    # Tire stack and oil drums outside the garage.
    for tire_y in [0.28, 0.72, 1.16]:
        var tire := MeshInstance3D.new()
        var tire_mesh := CylinderMesh.new()
        tire_mesh.top_radius = 0.48
        tire_mesh.bottom_radius = 0.48
        tire_mesh.height = 0.24
        tire.mesh = tire_mesh
        tire.position = Vector3(-33.5, tire_y, -10.5)
        tire.rotation_degrees.z = 90
        var tire_mat := StandardMaterial3D.new()

        tire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
        tire.material_override = tire_mat
        add_child(tire)
    for drum_x in [-31.8, -30.4]:
        var drum := MeshInstance3D.new()
        var drum_mesh := CylinderMesh.new()
        drum_mesh.top_radius = 0.42
        drum_mesh.bottom_radius = 0.42
        drum_mesh.height = 1.0
        drum.mesh = drum_mesh
        drum.position = Vector3(drum_x, 0.5, -10.5)
        var drum_mat := StandardMaterial3D.new()

        drum_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        drum_mat.albedo_color = Color(0.18, 0.32, 0.48) if drum_x < -31.0 else Color(0.48, 0.22, 0.12)
        drum.material_override = drum_mat
        add_child(drum)


func _detail_sphere(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh.radial_segments = 8
    mesh.rings = 5
    item.mesh = mesh
    item.position = pos
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.roughness = 0.96
    item.material_override = mat
    parent.add_child(item)
    return item

func _make_landscape_detail() -> void:
    # Low-poly bushes and stones around the village; mesh-only props keep collision count low.
    for i in range(34):
        var x := float((i * 19) % 112) - 56.0
        var z := float((i * 31) % 118) - 59.0
        if abs(x) < 10.0 and abs(z) < 48.0:
            continue
        var green := Color(0.13, 0.28, 0.10) if i % 2 == 0 else Color(0.19, 0.34, 0.13)
        _detail_sphere(self, 0.75 + float(i % 3) * 0.18, 1.0 + float(i % 3) * 0.25, Vector3(x, 0.55, z), green)
    for i in range(18):
        var x := float((i * 13) % 90) - 45.0
        var z := float((i * 17) % 100) - 50.0
        if abs(x) < 8.0:
            continue
        var stone := _detail_sphere(self, 0.32 + float(i % 3) * 0.12, 0.45, Vector3(x, 0.18, z), Color(0.34, 0.35, 0.32))
        stone.scale = Vector3(1.4, 0.7, 1.0)
    # Small roadside reflector posts make the road easier to read at night.
    for z in range(-44, 46, 12):
        for x in [-6.9, 6.9]:
            _detail_box(self, Vector3(0.16, 0.72, 0.16), Vector3(x, 0.36, z), Color(0.82, 0.78, 0.63))
            _detail_box(self, Vector3(0.18, 0.14, 0.18), Vector3(x, 0.58, z), Color(0.72, 0.12, 0.07))

func _make_player() -> void:
    player = CharacterBody3D.new()
    player.set_script(PLAYER_SCRIPT)
    # Start just outside the front door of the player's village home.
    player.position = Vector3(-16, 1.2, 14.0)
    player.rotation.y = 0.0 # Stand outside the front door and face the house.
    add_child(player)

func _make_car(pos: Vector3) -> void:
    var car := CharacterBody3D.new()
    car.set_script(CAR_SCRIPT)
    car.position = pos
    add_child(car)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 50
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(layer)
    pause_button = Button.new()
    pause_button.text = "Ⅱ  توقف"
    pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
    pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_button.focus_mode = Control.FOCUS_NONE
    pause_button.z_index = 1000
    pause_button.position = Vector2(18, 54)
    pause_button.size = Vector2(126, 48)
    pause_button.add_theme_font_size_override("font_size", 18)
    _style_menu_button(pause_button, true)
    pause_button.pressed.connect(_toggle_pause_menu)
    layer.add_child(pause_button)

    status_label = Label.new()
    status_label.position = Vector2(18, 14)
    status_label.add_theme_font_size_override("font_size", 21)
    layer.add_child(status_label)

    wallet_button = Button.new()
    wallet_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    wallet_button.offset_left = -142
    wallet_button.offset_top = -112
    wallet_button.offset_right = -10
    wallet_button.offset_bottom = -72
    wallet_button.text = "💰 %d" % money
    wallet_button.add_theme_font_size_override("font_size", 17)
    _style_menu_button(wallet_button, true)
    wallet_button.pressed.connect(open_wallet)
    layer.add_child(wallet_button)

    hunger_label = Label.new()
    hunger_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    hunger_label.offset_left = -142
    hunger_label.offset_top = -64
    hunger_label.offset_right = -10
    hunger_label.offset_bottom = -28
    hunger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hunger_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    hunger_label.add_theme_font_size_override("font_size", 16)
    hunger_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.48))
    layer.add_child(hunger_label)

    thirst_label = Label.new()
    thirst_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    thirst_label.offset_left = -142
    thirst_label.offset_top = -24
    thirst_label.offset_right = -10
    thirst_label.offset_bottom = 12
    thirst_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    thirst_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    thirst_label.add_theme_font_size_override("font_size", 16)
    thirst_label.add_theme_color_override("font_color", Color(0.52, 0.82, 1.0))
    layer.add_child(thirst_label)

    vehicle_status_label = Label.new()
    vehicle_status_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    vehicle_status_label.offset_left = -166
    vehicle_status_label.offset_top = 18
    vehicle_status_label.offset_right = -10
    vehicle_status_label.offset_bottom = 66
    vehicle_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vehicle_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    vehicle_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    vehicle_status_label.add_theme_font_size_override("font_size", 15)
    vehicle_status_label.add_theme_color_override("font_color", Color(0.72, 1.0, 0.76))
    layer.add_child(vehicle_status_label)

    var dialogue_panel := PanelContainer.new()
    dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    dialogue_panel.offset_left = 22
    dialogue_panel.offset_right = -22
    dialogue_panel.offset_top = -166
    dialogue_panel.offset_bottom = -18
    var dialogue_style := StyleBoxFlat.new()
    dialogue_style.bg_color = Color(0.025, 0.035, 0.045, 0.91)
    dialogue_style.border_color = Color(1.0, 0.68, 0.20, 0.95)
    dialogue_style.set_border_width_all(2)
    dialogue_style.set_corner_radius_all(12)
    dialogue_style.content_margin_left = 10
    dialogue_style.content_margin_right = 10
    dialogue_style.content_margin_top = 5
    dialogue_style.content_margin_bottom = 5
    dialogue_panel.add_theme_stylebox_override("panel", dialogue_style)
    dialogue_panel.visible = false
    layer.add_child(dialogue_panel)

    help_label = Label.new()
    help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    help_label.add_theme_font_size_override("font_size", 16)
    help_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
    help_label.custom_minimum_size = Vector2(0, 132)
    help_label.text_direction = Control.TEXT_DIRECTION_RTL
    dialogue_panel.add_child(help_label)
    dialogue_panel.set_meta("dialogue_label", true)
    set_meta("dialogue_panel", dialogue_panel)

    interaction_label = Label.new()
    interaction_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    interaction_label.offset_left = 0
    interaction_label.offset_right = 0
    interaction_label.offset_top = -116
    interaction_label.offset_bottom = -92
    interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    interaction_label.add_theme_font_size_override("font_size", 14)
    interaction_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
    interaction_label.visible = false
    layer.add_child(interaction_label)
    _refresh_hud()

func _toggle_pause_menu() -> void:
    if not game_started:
        return
    if pause_layer != null:
        _close_pause_menu()
        return
    # Keep the pause UI responsive even while the scene tree is paused.
    get_tree().paused = true
    pause_layer = CanvasLayer.new()
    pause_layer.layer = 60
    pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(pause_layer)

    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.0, 0.0, 0.0, 0.72)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_layer.add_child(shade)

    var panel := Panel.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-190, -220)
    panel.size = Vector2(380, 440)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.055, 0.065, 0.99)
    panel_style.border_color = Color(0.92, 0.66, 0.20, 1.0)
    panel_style.set_border_width_all(3)
    panel_style.set_corner_radius_all(20)
    panel.add_theme_stylebox_override("panel", panel_style)
    pause_layer.add_child(panel)

    var title := Label.new()
    title.text = "بازی متوقف شد"
    title.position = Vector2(20, 18)
    title.size = Vector2(340, 52)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 28)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
    panel.add_child(title)

    var resume := Button.new()
    resume.text = "▶  ادامه بازی"
    resume.position = Vector2(42, 88)
    resume.size = Vector2(296, 56)
    resume.add_theme_font_size_override("font_size", 21)
    _style_menu_button(resume, true)
    resume.pressed.connect(_close_pause_menu)
    panel.add_child(resume)

    var settings := Button.new()
    settings.text = "⚙  تنظیمات"
    settings.position = Vector2(42, 154)
    settings.size = Vector2(296, 52)
    settings.add_theme_font_size_override("font_size", 20)
    _style_menu_button(settings)
    settings.pressed.connect(_show_pause_settings)
    panel.add_child(settings)

    var save := Button.new()
    save.text = "💾  ذخیره بازی"
    save.position = Vector2(42, 216)
    save.size = Vector2(296, 52)
    save.add_theme_font_size_override("font_size", 20)
    _style_menu_button(save)
    save.pressed.connect(_save_from_pause)
    panel.add_child(save)

    var exit := Button.new()
    exit.text = "⏻  خروج از بازی"
    exit.position = Vector2(42, 278)
    exit.size = Vector2(296, 52)
    exit.add_theme_font_size_override("font_size", 20)
    _style_menu_button(exit)
    exit.pressed.connect(_save_and_exit_game)
    panel.add_child(exit)

    var hint := Label.new()
    hint.text = "با دکمهٔ توقف، هر وقت خواستی برگرد."
    hint.position = Vector2(22, 354)
    hint.size = Vector2(336, 34)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.76))
    panel.add_child(hint)


func _return_pause_menu() -> void:
    if pause_layer != null:
        pause_layer.queue_free()
        pause_layer = null
    get_tree().paused = false
    _toggle_pause_menu()


func _save_and_exit_game() -> void:
    save_game()
    get_tree().paused = false
    get_tree().quit()


func _close_pause_menu() -> void:
    if pause_layer != null:
        pause_layer.queue_free()
        pause_layer = null
    get_tree().paused = false


func _save_from_pause() -> void:
    save_game()
    if pause_layer == null:
        return
    var notice := Label.new()
    notice.text = "✓ بازی با موفقیت ذخیره شد"
    notice.position = Vector2(20, 396)
    notice.size = Vector2(340, 28)
    notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    notice.add_theme_font_size_override("font_size", 16)
    notice.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62))
    pause_layer.add_child(notice)


func _show_pause_settings() -> void:
    if pause_layer == null:
        return
    for child in pause_layer.get_children():
        if child is Panel:
            child.queue_free()
    var panel := Panel.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-190, -180)
    panel.size = Vector2(380, 360)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.055, 0.065, 0.99)
    panel_style.border_color = Color(0.92, 0.66, 0.20, 1.0)
    panel_style.set_border_width_all(3)
    panel_style.set_corner_radius_all(20)
    panel.add_theme_stylebox_override("panel", panel_style)
    pause_layer.add_child(panel)
    var title := Label.new()
    title.text = "تنظیمات بازی"
    title.position = Vector2(20, 24)
    title.size = Vector2(340, 48)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
    panel.add_child(title)
    var info := Label.new()
    info.text = "حالت نمایش: افقی\nکیفیت گرافیک: سبک و مناسب گوشی\nبرای روان‌تر شدن بازی، سایه‌های سنگین خاموش‌اند."
    info.position = Vector2(28, 104)
    info.size = Vector2(324, 128)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size", 18)
    info.add_theme_color_override("font_color", Color(0.9, 0.93, 0.9))
    panel.add_child(info)
    var back := Button.new()
    back.text = "بازگشت"
    back.position = Vector2(42, 260)
    back.size = Vector2(296, 54)
    back.add_theme_font_size_override("font_size", 20)
    _style_menu_button(back, true)
    back.pressed.connect(_return_pause_menu)
    panel.add_child(back)


func _make_mobile_controls() -> void:
    var controls := Control.new()
    controls.set_script(MOBILE_SCRIPT)
    controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    controls.player = player
    controls.mouse_filter = Control.MOUSE_FILTER_STOP
    var overlay := CanvasLayer.new()
    add_child(overlay)
    overlay.add_child(controls)

func _refresh_hud() -> void:
    if wallet_button:
        wallet_button.text = "💰 %d" % money
    var active_car = player.active_car if player != null else null
    if hunger_label:
        hunger_label.text = "🍔 %d%%" % hunger
        hunger_label.visible = active_car == null
    if thirst_label:
        thirst_label.text = "💧 %d%%" % thirst
        thirst_label.visible = active_car == null
    if vehicle_status_label:
        vehicle_status_label.visible = active_car != null
        if active_car != null:
            vehicle_status_label.text = "⛽ %d%%\n🚗 %d%%" % [int(active_car.fuel), int(active_car.condition)]
    if status_label:
        var job_text := ""
        match active_job:
            "delivery":
                job_text = "   |   مأموریت: تحویل بسته"
            "taxi":
                job_text = "   |   مأموریت: مسافرکشی"
            "repair":
                job_text = "   |   مأموریت: مشتری تعمیرگاه"
        status_label.text = "روز: %d   |   ساعت: %02d:00%s" % [day, int(world_clock), job_text]

func open_wallet() -> void:
    if wallet_layer != null:
        wallet_layer.queue_free()
    wallet_layer = CanvasLayer.new()
    wallet_layer.layer = 35
    add_child(wallet_layer)

    var dim := ColorRect.new()
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0.0, 0.0, 0.0, 0.62)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    wallet_layer.add_child(dim)

    var panel := Panel.new()
    panel.position = Vector2(265, 105)
    panel.size = Vector2(430, 330)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.055, 0.065, 0.99)
    panel_style.border_color = Color(1.0, 0.70, 0.20, 1.0)
    panel_style.set_border_width_all(3)
    panel_style.set_corner_radius_all(20)
    panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
    panel_style.shadow_size = 12
    panel.add_theme_stylebox_override("panel", panel_style)
    wallet_layer.add_child(panel)

    var title := Label.new()
    title.text = "کیف پول من"
    title.position = Vector2(20, 18)
    title.size = Vector2(390, 48)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 29)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
    panel.add_child(title)

    var balance := Label.new()
    balance.text = "موجودی فعلی:  %d  سکه" % money
    balance.position = Vector2(25, 88)
    balance.size = Vector2(380, 62)
    balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    balance.add_theme_font_size_override("font_size", 26)
    balance.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62))
    panel.add_child(balance)

    var separator := ColorRect.new()
    separator.position = Vector2(42, 164)
    separator.size = Vector2(346, 2)
    separator.color = Color(1.0, 0.70, 0.20, 0.75)
    panel.add_child(separator)

    var info := Label.new()
    info.text = "راه‌های درآمد:\nتحویل بسته: ۴۵ سکه\nمسافرکشی: ۶۰ سکه\nتعمیر ماشین مشتری: ۷۵ سکه"
    info.position = Vector2(30, 180)
    info.size = Vector2(370, 105)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size", 19)
    info.add_theme_color_override("font_color", Color(0.92, 0.94, 0.90))
    panel.add_child(info)

    var close_button := Button.new()
    close_button.text = "بستن"
    close_button.position = Vector2(125, 282)
    close_button.size = Vector2(180, 38)
    close_button.add_theme_font_size_override("font_size", 18)
    _style_menu_button(close_button)
    panel.add_child(close_button)
    close_button.pressed.connect(close_wallet)

func close_wallet() -> void:
    if wallet_layer != null:
        wallet_layer.queue_free()
        wallet_layer = null

func _update_interaction_hint() -> void:
    if interaction_label == null or player == null or not game_started:
        return
    var nearest_kind := ""
    var best := INF
    var actor_position: Vector3 = player.active_car.global_position if player.active_car != null else player.global_position
    for point in get_tree().get_nodes_in_group("world_interactables"):
        var distance := Vector2(actor_position.x, actor_position.z).distance_to(Vector2(point.global_position.x, point.global_position.z))
        var kind := str(point.get_meta("kind", ""))
        var limit := 2.4 if kind == "house_door" else (7.0 if kind == "mechanic" else 3.6)
        if distance < limit and distance < best:
            best = distance
            nearest_kind = kind
    if nearest_kind.is_empty():
        interaction_label.visible = false
        return
    var prompt := "برای تعامل، دکمه «تعامل» را بزن"
    if nearest_kind == "story":
        prompt = "برای صحبت، دکمه «تعامل» را بزن"
    elif nearest_kind == "house_door":
        prompt = "برای باز یا بسته کردن در، نزدیک شو و «تعامل» را بزن"
    elif nearest_kind == "shop":
        prompt = "برای خرید خوراکی، دکمه «تعامل» را بزن"
    elif nearest_kind == "mechanic":
        prompt = "برای صحبت با حاجی آچار، دکمه «تعامل» را بزن"
    elif nearest_kind == "story_start":
        prompt = "برای شروع ماجرای مرغ، تعامل را بزن"
    elif nearest_kind == "corn_pickup":
        prompt = "برای برداشتن ذرت، تعامل را بزن"
    elif nearest_kind == "corn_drop":
        prompt = "برای گذاشتن ذرت، تعامل را بزن"
    elif nearest_kind == "chicken_boss":
        prompt = "برای صحبت با رئیس مرغی، تعامل را بزن"
    interaction_label.text = prompt
    interaction_label.visible = true

func show_character_dialogue(message: String) -> void:
    # Split multi-speaker dialogue into readable, sequential speech bubbles.
    if help_label == null:
        return
    for raw_line in message.split("\n", false):
        var line := raw_line.strip_edges()
        if not line.is_empty():
            dialogue_queue.append(line)
    if message_time <= 0.0:
        _display_next_character_dialogue()

func _display_next_character_dialogue() -> void:
    if help_label == null or dialogue_queue.is_empty():
        return
    var line: String = dialogue_queue.pop_front()
    help_label.text = line
    help_label.text_direction = Control.TEXT_DIRECTION_RTL
    help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message_time = clampf(2.8 + float(line.length()) * 0.045, 3.5, 6.5)
    var dialogue_panel = get_meta("dialogue_panel", null)
    if dialogue_panel:
        dialogue_panel.visible = true

func show_message(_message: String) -> void:
    # Keep non-character gameplay popups disabled as requested.
    dialogue_queue.clear()
    message_time = 0.0
    if help_label:
        help_label.text = ""
    var dialogue_panel = get_meta("dialogue_panel", null)
    if dialogue_panel:
        dialogue_panel.visible = false

func earn_money(amount: int) -> void:
    money += amount
    save_game()
    _refresh_hud()

func change_weather() -> void:
    weather_state = 1 - weather_state
    if weather_state == 1:
        show_message("هوا ابری شد.")
    else:
        show_message("هوا صاف شد.")
    save_game()
    _refresh_hud()

func rest_at_city_home() -> void:
    day += 1
    hunger = mini(100, hunger + 35)
    show_message("در خانه شهر استراحت کردی. روز تازه شروع شد.")
    save_game()
    _refresh_hud()

func do_small_job() -> void:
    open_job_board()

func open_job_board() -> void:
    if job_menu_layer != null:
        job_menu_layer.queue_free()
    job_menu_layer = CanvasLayer.new()
    job_menu_layer.layer = 30
    add_child(job_menu_layer)
    var panel := Panel.new()
    panel.position = Vector2(70, 55)
    panel.size = Vector2(500, 410)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.055, 0.065, 0.98)
    style.border_color = Color(1.0, 0.68, 0.20, 1.0)
    style.set_border_width_all(3)
    style.set_corner_radius_all(18)
    panel.add_theme_stylebox_override("panel", style)
    job_menu_layer.add_child(panel)
    var title := Label.new()
    title.text = "تابلوی کارهای دهکده"
    title.position = Vector2(20, 16)
    title.size = Vector2(460, 48)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
    panel.add_child(title)
    var info := Label.new()
    info.text = "یک مأموریت انتخاب کن؛ مقصد را پیدا کن و دستمزد بگیر!"
    info.position = Vector2(20, 65)
    info.size = Vector2(460, 34)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size", 16)
    panel.add_child(info)
    var jobs := [
        ["تحویل بسته به مغازه‌دار  +۴۵ سکه", "delivery"],
        ["مسافرکشی تا خانه شهر  +۶۰ سکه", "taxi"],
        ["تعمیر ماشین مشتری  +۷۵ سکه", "repair"]
    ]
    var y := 115
    for job in jobs:
        var button := Button.new()
        button.text = job[0]
        button.position = Vector2(45, y)
        button.size = Vector2(410, 58)
        button.add_theme_font_size_override("font_size", 19)
        panel.add_child(button)
        var job_id: String = job[1]
        button.pressed.connect(func(): start_job(job_id))
        y += 72
    var close_button := Button.new()
    close_button.text = "بستن"
    close_button.position = Vector2(155, 340)
    close_button.size = Vector2(190, 48)
    panel.add_child(close_button)
    close_button.pressed.connect(close_job_board)

func close_job_board() -> void:
    if job_menu_layer != null:
        job_menu_layer.queue_free()
        job_menu_layer = null

func open_car_dealer() -> void:
    if car_dealer_layer != null:
        car_dealer_layer.queue_free()
    car_dealer_layer = CanvasLayer.new()
    car_dealer_layer.layer = 30
    add_child(car_dealer_layer)
    var panel := Panel.new()
    panel.position = Vector2(90, 85)
    panel.size = Vector2(460, 330)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.055, 0.065, 0.98)
    style.border_color = Color(0.92, 0.62, 0.16, 1.0)
    style.set_border_width_all(3)
    style.set_corner_radius_all(18)
    panel.add_theme_stylebox_override("panel", style)
    car_dealer_layer.add_child(panel)
    var title := Label.new()
    title.text = "نمایشگاه ماشین‌های دست‌دوم"
    title.position = Vector2(15, 18)
    title.size = Vector2(430, 48)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 23)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
    panel.add_child(title)
    var sell_button := Button.new()
    sell_button.text = "فروش ماشین فعلی  +۱۸۰ سکه"
    sell_button.position = Vector2(35, 95)
    sell_button.size = Vector2(390, 58)
    sell_button.add_theme_font_size_override("font_size", 19)
    panel.add_child(sell_button)
    sell_button.pressed.connect(sell_current_car)
    var buy_button := Button.new()
    buy_button.text = "خرید ماشین کارکرده  ۳۲۰ سکه"
    buy_button.position = Vector2(35, 170)
    buy_button.size = Vector2(390, 58)
    buy_button.add_theme_font_size_override("font_size", 19)
    panel.add_child(buy_button)
    buy_button.pressed.connect(buy_used_car)
    var close_button := Button.new()
    close_button.text = "بستن"
    close_button.position = Vector2(145, 255)
    close_button.size = Vector2(170, 45)
    panel.add_child(close_button)
    close_button.pressed.connect(close_car_dealer)

func close_car_dealer() -> void:
    if car_dealer_layer != null:
        car_dealer_layer.queue_free()
        car_dealer_layer = null

func sell_current_car() -> void:
    if player != null and player.active_car != null:
        show_message("اول از ماشین پیاده شو تا نمایشگاه‌دار بتونه معامله کنه!")
        return
    var cars := get_tree().get_nodes_in_group("drivable_car")
    if cars.is_empty():
        show_message("ماشینی نداری که بفروشی؛ اول یک ماشین بخر!")
        return
    var car := cars[0]
    car_owned = false
    car.remove_from_group("drivable_car")
    car.queue_free()
    money += 180
    close_car_dealer()
    show_message("ماشین را ۱۸۰ سکه فروختی. نمایشگاه‌دار گفت: «قول می‌دم صاحب بعدیش کمتر باهاش دعوا کنه!»")
    save_game()
    _refresh_hud()

func buy_used_car() -> void:
    if not get_tree().get_nodes_in_group("drivable_car").is_empty():
        show_message("هنوز ماشین داری! اول ماشین فعلی را بفروش.")
        return
    if money < 320:
        show_message("برای خرید ماشین کارکرده ۳۲۰ سکه لازم داری.")
        return
    money -= 320
    car_owned = true
    _make_car(Vector3(-24.5, 0.0, 8.0))
    close_car_dealer()
    show_message("ماشین کارکرده خریدی! فروشنده گفت فقط سه بار تصادف داشته؛ سه بارِ خیلی بزرگ!")
    save_game()
    _refresh_hud()

func start_job(job_id: String) -> void:
    if not active_job.is_empty():
        show_message("اول مأموریت فعلی را تمام کن؛ کارفرماها صف کشیده‌اند!")
        return
    if int(job_last_day.get(job_id, -1)) == day:
        show_message("این مأموریت را امروز انجام داده‌ای. فردا دوباره سر بزن!")
        return
    active_job = job_id
    close_job_board()
    match job_id:
        "delivery":
            show_message("بسته را بردار و به مغازه‌دارِ نزدیک سوپرمارکت شهر تحویل بده. مراقب باش بسته را با ساندویچ اشتباه نگیری!")
        "taxi":
            show_message("مسافر منتظر است! به ایستگاه کنار خانه شهر برو و کرایه ۶۰ سکه‌ای را بگیر.")
        "repair":
            show_message("یک مشتری کنار تعمیرگاه منتظر است. برو پیش او تا ماشینش را تحویل بگیری؛ دستمزد ۷۵ سکه است.")
    _refresh_hud()
    save_game()

func complete_job(job_id: String) -> void:
    if active_job != job_id:
        show_message("اینجا فعلاً کاری برای تحویل دادن نداری.")
        return
    var reward := 0
    var result_text := ""
    match job_id:
        "delivery":
            reward = 45
            result_text = "بسته سالم رسید! مغازه‌دار گفت حتی پستچی اداره هم این‌قدر سریع نیست."
        "taxi":
            reward = 60
            result_text = "مسافر رسید و ۶۰ سکه کرایه داد؛ فقط گفت دفعه بعد آرام‌تر از دست‌اندازها رد شو!"
        "repair":
            reward = 75
            result_text = "ماشین مشتری را تحویل دادی و ۷۵ سکه گرفتی. حاجی آچار از حسادت آچار را قورت داد!"
    money += reward
    job_last_day[job_id] = day
    active_job = ""
    show_message(result_text)
    save_game()
    _refresh_hud()

func buy_snack() -> void:
    if money >= 8:
        money -= 8
        hunger = mini(100, hunger + 25)
        show_message("خوراکی خریدی؛ گرسنگی کمتر شد.")
    else:
        show_message("پول کافی نداری.")
    save_game()
    _refresh_hud()

func rest_at_home() -> void:
    day += 1
    hunger = mini(100, hunger + 35)
    show_message("استراحت کردی. روز تازه شروع شد.")
    save_game()
    _refresh_hud()

func save_game() -> void:
    var data := ConfigFile.new()
    data.set_value("player", "money", money)
    data.set_value("player", "day", day)
    data.set_value("player", "hunger", hunger)
    data.set_value("player", "thirst", thirst)
    data.set_value("jobs", "active_job", active_job)
    data.set_value("story", "step", story_step)
    data.set_value("story", "elapsed", story_elapsed)
    data.set_value("story", "finished", story_finished)
    data.set_value("story", "chicken_stage", chicken_story_stage)
    data.set_value("jobs", "last_day", job_last_day)
    data.set_value("car", "owned", car_owned)
    var cars := get_tree().get_nodes_in_group("drivable_car")
    if not cars.is_empty():
        data.set_value("car", "fuel", cars[0].fuel)
        data.set_value("car", "condition", cars[0].condition)
    data.set_value("world", "clock", world_clock)
    data.set_value("world", "weather", weather_state)
    var result := data.save("user://garage_save.cfg")
    if result != OK:
        push_warning("Could not save game: %s" % error_string(result))

func _restore_car_state(data: ConfigFile) -> void:
    car_owned = bool(data.get_value("car", "owned", true))
    var cars := get_tree().get_nodes_in_group("drivable_car")
    if not car_owned:
        for car in cars:
            car.remove_from_group("drivable_car")
            car.queue_free()
        return
    if cars.is_empty():
        _make_car(Vector3(-24.5, 0.0, 8.0))
        cars = get_tree().get_nodes_in_group("drivable_car")
    if not cars.is_empty():
        cars[0].fuel = clampf(float(data.get_value("car", "fuel", cars[0].fuel)), 0.0, 100.0)
        cars[0].condition = clampf(float(data.get_value("car", "condition", cars[0].condition)), 0.0, 100.0)

func load_game() -> void:
    var data := ConfigFile.new()
    var result := data.load("user://garage_save.cfg")
    if result != OK:
        show_message("هنوز فایل ذخیره‌ای وجود ندارد.")
        return
    money = int(data.get_value("player", "money", money))
    day = int(data.get_value("player", "day", day))
    hunger = int(data.get_value("player", "hunger", hunger))
    thirst = int(data.get_value("player", "thirst", thirst))
    active_job = str(data.get_value("jobs", "active_job", active_job))
    story_step = int(data.get_value("story", "step", story_step))
    story_elapsed = float(data.get_value("story", "elapsed", story_elapsed))
    story_finished = bool(data.get_value("story", "finished", story_finished))
    chicken_story_stage = int(data.get_value("story", "chicken_stage", chicken_story_stage))
    _restore_chicken_story_state()
    job_last_day = data.get_value("jobs", "last_day", job_last_day)
    _restore_car_state(data)
    world_clock = float(data.get_value("world", "clock", world_clock))
    weather_state = int(data.get_value("world", "weather", weather_state))
    _update_daylight()
    _refresh_hud()
    show_message("ذخیره بازی بارگذاری شد.")

func _load_game() -> void:
    var data := ConfigFile.new()
    if data.load("user://garage_save.cfg") != OK:
        return
    money = int(data.get_value("player", "money", money))
    day = int(data.get_value("player", "day", day))
    hunger = int(data.get_value("player", "hunger", hunger))
    story_step = int(data.get_value("story", "step", story_step))
    story_finished = bool(data.get_value("story", "finished", story_finished))
    chicken_story_stage = int(data.get_value("story", "chicken_stage", chicken_story_stage))
    _restore_chicken_story_state()
    active_job = str(data.get_value("jobs", "active_job", active_job))
    chicken_story_stage = int(data.get_value("story", "chicken_stage", chicken_story_stage))
    job_last_day = data.get_value("jobs", "last_day", job_last_day)
    _restore_car_state(data)
    world_clock = float(data.get_value("world", "clock", world_clock))
    weather_state = int(data.get_value("world", "weather", weather_state))

func _make_city_supermarket() -> void:
    # Separate walk-in supermarket in the town district.
    var center := Vector3(49.0, 0.0, 2.0)
    var size := Vector3(12.0, 5.0, 10.0)
    _box(self, Vector3(size.x, 0.28, size.z), center + Vector3(0, 0.14, 0), Color(0.34, 0.34, 0.31))
    _box(self, Vector3(0.28, size.y, size.z), center + Vector3(-size.x * 0.5 + 0.14, size.y * 0.5, 0), Color(0.70, 0.72, 0.68))
    _box(self, Vector3(0.28, size.y, size.z), center + Vector3(size.x * 0.5 - 0.14, size.y * 0.5, 0), Color(0.70, 0.72, 0.68))
    _box(self, Vector3(size.x, size.y, 0.28), center + Vector3(0, size.y * 0.5, -size.z * 0.5 + 0.14), Color(0.70, 0.72, 0.68))
    # Front wall split into two sections leaves a real entrance opening.
    _box(self, Vector3(4.8, size.y, 0.28), center + Vector3(-3.6, size.y * 0.5, size.z * 0.5 - 0.14), Color(0.70, 0.72, 0.68))
    _box(self, Vector3(4.8, size.y, 0.28), center + Vector3(3.6, size.y * 0.5, size.z * 0.5 - 0.14), Color(0.70, 0.72, 0.68))
    _detail_box(self, Vector3(2.35, 3.0, 0.10), center + Vector3(0, 1.5, size.z * 0.5 + 0.06), Color(0.12, 0.32, 0.40), 0.22, 0.1)
    _detail_box(self, Vector3(size.x + 0.8, 0.22, size.z + 0.8), center + Vector3(0, size.y + 0.12, 0), Color(0.16, 0.22, 0.25), 0.8)
    _detail_box(self, Vector3(12.2, 0.34, 0.32), center + Vector3(0, 4.2, size.z * 0.5 + 0.28), Color(0.78, 0.12, 0.08), 0.75)
    var sign := Label3D.new()
    sign.text = "سوپرمارکت شهر"
    sign.position = center + Vector3(0, 4.28, size.z * 0.5 + 0.48)
    sign.font_size = 64
    sign.pixel_size = 0.012
    sign.modulate = Color(1.0, 0.9, 0.55)
    add_child(sign)
    # Interior shelves are visual-only to keep the narrow entrance clear.
    for shelf_x in [45.0, 49.0, 53.0]:
        _detail_box(self, Vector3(0.65, 1.8, 3.8), Vector3(shelf_x, 1.0, 1.2), Color(0.38, 0.25, 0.14))
        for shelf_y in [0.55, 1.05, 1.55]:
            _detail_box(self, Vector3(0.72, 0.08, 3.9), Vector3(shelf_x, shelf_y, 1.2), Color(0.72, 0.65, 0.48))

func _make_traffic() -> void:
    var traffic_positions := [
        Vector3(-3.0, 0.0, -30.0),
        Vector3(3.0, 0.0, 8.0),
        Vector3(-3.0, 0.0, 35.0)
    ]
    for i in range(traffic_positions.size()):
        var vehicle := AnimatableBody3D.new()
        vehicle.name = "TrafficCar%d" % i
        vehicle.set_script(TRAFFIC_SCRIPT)
        vehicle.position = traffic_positions[i]
        # Calm village/city traffic: speeds are metres per second
        # (roughly 22, 29 and 32 km/h), varied by vehicle type.
        var traffic_speeds := [8.5, 7.0, 6.0]
        vehicle.set("travel_speed", traffic_speeds[i])
        vehicle.set("start_z", -96.0)
        vehicle.set("end_z", 96.0)
        vehicle.set("direction", 1.0 if i % 2 == 0 else -1.0)
        add_child(vehicle)

func _make_animals() -> void:
    var cow := Node3D.new()
    cow.name = "Cow"
    cow.set_script(ANIMAL_SCRIPT)
    cow.set("animal_type", "cow")
    cow.set("wander_speed", 0.55)
    cow.position = Vector3(-28, 0, 22)
    add_child(cow)
    var chicken_a := Node3D.new()
    chicken_a.name = "ChickenA"
    chicken_a.set_script(ANIMAL_SCRIPT)
    chicken_a.set("animal_type", "chicken")
    chicken_a.set("wander_speed", 0.8)
    chicken_a.position = Vector3(23, 0, 15)
    add_child(chicken_a)
    var chicken_b := Node3D.new()
    chicken_b.name = "ChickenB"
    chicken_b.set_script(ANIMAL_SCRIPT)
    chicken_b.set("animal_type", "chicken")
    chicken_b.set("wander_speed", 0.7)
    chicken_b.position = Vector3(25, 0, 17)
    add_child(chicken_b)


func _make_chicken_story() -> void:
    story_chicken = Node3D.new()
    story_chicken.name = "StoryChicken"
    story_chicken.position = Vector3(-9.0, 0.0, 15.0)
    var feather := StandardMaterial3D.new()

    feather.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    feather.albedo_color = Color(0.94, 0.88, 0.66)
    var body := MeshInstance3D.new()
    var body_mesh := SphereMesh.new()
    body_mesh.radius = 0.48
    body_mesh.height = 0.78
    body.mesh = body_mesh
    body.position = Vector3(0, 0.58, 0)
    body.material_override = feather
    story_chicken.add_child(body)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.28
    head_mesh.height = 0.48
    head.mesh = head_mesh
    head.position = Vector3(0, 1.08, -0.30)
    head.material_override = feather
    story_chicken.add_child(head)
    var beak := MeshInstance3D.new()
    var beak_mesh := BoxMesh.new()
    beak_mesh.size = Vector3(0.22, 0.12, 0.22)
    beak.mesh = beak_mesh
    beak.position = Vector3(0, 1.03, -0.58)
    var beak_mat := StandardMaterial3D.new()

    beak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    beak_mat.albedo_color = Color(0.95, 0.48, 0.08)
    beak.material_override = beak_mat
    story_chicken.add_child(beak)
    var comb := MeshInstance3D.new()
    var comb_mesh := SphereMesh.new()
    comb_mesh.radius = 0.13
    comb_mesh.height = 0.22
    comb.mesh = comb_mesh
    comb.position = Vector3(0, 1.38, -0.28)
    var comb_mat := StandardMaterial3D.new()

    comb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    comb_mat.albedo_color = Color(0.78, 0.12, 0.10)
    comb.material_override = comb_mat
    story_chicken.add_child(comb)
    for side in [-1.0, 1.0]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.045
        eye.mesh = eye_mesh
        eye.position = Vector3(side * 0.16, 1.12, -0.53)
        var eye_mat := StandardMaterial3D.new()

        eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        eye_mat.albedo_color = Color(0.04, 0.035, 0.025)
        eye.material_override = eye_mat
        story_chicken.add_child(eye)
    var title := Label3D.new()
    title.text = "مدیرعامل مرغی!"
    title.position = Vector3(0, 1.8, 0)
    title.font_size = 34
    title.pixel_size = 0.012
    title.modulate = Color(1.0, 0.78, 0.28)
    story_chicken.add_child(title)
    story_chicken.scale = Vector3(0.78, 0.78, 0.78)
    add_child(story_chicken)

    story_neighbor = Node3D.new()
    story_neighbor.name = "ChickenOwnerNeighbor"
    story_neighbor.position = Vector3(-12.0, 0.0, 15.0)
    var shirt := StandardMaterial3D.new()

    shirt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shirt.albedo_color = Color(0.55, 0.22, 0.13)
    var torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.25
    torso_mesh.height = 0.82
    torso.mesh = torso_mesh
    torso.position.y = 0.92
    torso.material_override = shirt
    story_neighbor.add_child(torso)
    var neighbor_pants := StandardMaterial3D.new()

    neighbor_pants.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    neighbor_pants.albedo_color = Color(0.16, 0.18, 0.20)
    for side in [-1.0, 1.0]:
        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.105
        leg_mesh.height = 0.66
        leg.mesh = leg_mesh
        leg.position = Vector3(side * 0.14, 0.34, 0.0)
        leg.material_override = neighbor_pants
        story_neighbor.add_child(leg)
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.085
        arm_mesh.height = 0.58
        arm.mesh = arm_mesh
        arm.position = Vector3(side * 0.34, 0.98, 0.0)
        arm.rotation.z = side * -0.18
        arm.material_override = shirt
        story_neighbor.add_child(arm)
    var skin := StandardMaterial3D.new()

    skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    skin.albedo_color = Color(0.79, 0.57, 0.42)
    var face := MeshInstance3D.new()
    var face_mesh := SphereMesh.new()
    face_mesh.radius = 0.16
    face.mesh = face_mesh
    face.position = Vector3(0, 1.57, -0.015)
    face.material_override = skin
    story_neighbor.add_child(face)
    var hair := MeshInstance3D.new()
    var hair_mesh := SphereMesh.new()
    hair_mesh.radius = 0.17
    hair_mesh.height = 0.18
    hair.mesh = hair_mesh
    hair.position = Vector3(0, 1.69, 0.015)
    hair.material_override = _make_simple_material(Color(0.16, 0.10, 0.06))
    story_neighbor.add_child(hair)
    var eyes := _make_simple_material(Color(0.025, 0.02, 0.015))
    for side in [-1.0, 1.0]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.025
        eye.mesh = eye_mesh
        eye.position = Vector3(side * 0.065, 1.59, -0.158)
        eye.material_override = eyes
        story_neighbor.add_child(eye)
        var boot := MeshInstance3D.new()
        var boot_mesh := BoxMesh.new()
        boot_mesh.size = Vector3(0.28, 0.14, 0.38)
        boot.mesh = boot_mesh
        boot.position = Vector3(side * 0.14, 0.08, -0.06)
        boot.material_override = neighbor_pants
        story_neighbor.add_child(boot)
    var hat_brim := MeshInstance3D.new()
    var brim_mesh := CylinderMesh.new()
    brim_mesh.top_radius = 0.28
    brim_mesh.bottom_radius = 0.28
    brim_mesh.height = 0.06
    hat_brim.mesh = brim_mesh
    hat_brim.position = Vector3(0, 1.77, 0)
    hat_brim.material_override = _make_simple_material(Color(0.18, 0.11, 0.06))
    story_neighbor.add_child(hat_brim)
    var hat_top := MeshInstance3D.new()
    var top_mesh := CylinderMesh.new()
    top_mesh.top_radius = 0.18
    top_mesh.bottom_radius = 0.20
    top_mesh.height = 0.20
    hat_top.mesh = top_mesh
    hat_top.position = Vector3(0, 1.88, 0)
    hat_top.material_override = _make_simple_material(Color(0.18, 0.11, 0.06))
    story_neighbor.add_child(hat_top)
    var neighbor_name := Label3D.new()
    neighbor_name.text = "همسایه"
    neighbor_name.position.y = 2.08
    neighbor_name.font_size = 36
    neighbor_name.pixel_size = 0.012
    story_neighbor.add_child(neighbor_name)
    add_child(story_neighbor)

    corn_pickup_visual = Node3D.new()
    corn_pickup_visual.name = "StoryCorn"
    corn_pickup_visual.position = Vector3(-26.0, 0.0, -8.0)
    var corn_mesh := SphereMesh.new()
    corn_mesh.radius = 0.22
    corn_mesh.height = 0.58
    var corn := MeshInstance3D.new()
    corn.mesh = corn_mesh
    corn.position.y = 0.35
    var corn_mat := StandardMaterial3D.new()

    corn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    corn_mat.albedo_color = Color(1.0, 0.72, 0.12)
    corn.material_override = corn_mat
    corn_pickup_visual.add_child(corn)
    var corn_label := Label3D.new()
    corn_label.text = "ذرت"
    corn_label.position.y = 0.9
    corn_label.font_size = 38
    corn_label.pixel_size = 0.012
    corn_pickup_visual.add_child(corn_label)
    add_child(corn_pickup_visual)

func begin_chicken_chase() -> void:
    if chicken_story_stage != 0:
        show_character_dialogue("همسایه: ماجرای مرغ شروع شده؛ برو دنبالش سمت تعمیرگاه!")
        return
    chicken_story_stage = 1
    show_character_dialogue("همسایه: وای! مرغ فرار کرد! داره می‌ره سمت تعمیرگاه؛ جلوشو بگیر!")
    save_game()

func pick_up_story_corn() -> void:
    if chicken_story_stage != 2:
        show_message("فعلاً لازم نیست ذرت برداری.")
        return
    chicken_story_stage = 3
    if corn_pickup_visual:
        corn_pickup_visual.visible = false
    show_message("ذرت رو برداشتی. ببرش جلوی درِ تعمیرگاه تا مرغ دنبالش بیاد.")
    save_game()

func place_story_corn() -> void:
    if chicken_story_stage != 3:
        show_message("اول باید ذرت رو از کنار تعمیرگاه برداری.")
        return
    chicken_story_stage = 4
    show_message("ذرت رو جلوی در گذاشتی! حالا با مرغِ رئیس صحبت کن تا دنبال ذرت از تعمیرگاه بیرون بیاد.")
    save_game()

func talk_to_story_chicken() -> void:
    if chicken_story_stage == 1 or chicken_story_stage == 0:
        show_character_dialogue("مرغ: الان جلسهٔ مدیرعاملی دارم؛ لطفاً مزاحم نشو!")
    elif chicken_story_stage == 2 or chicken_story_stage == 3:
        show_character_dialogue("مرغ: بدون ذرت از دفترم بیرون نمیام!\nحاجی آچار: فقط حقوقت رو تخم‌مرغی حساب نکن؛ یخچالمون پره!")
    elif chicken_story_stage == 4:
        chicken_story_stage = 6
        show_character_dialogue("مرغ: ذرت؟! جلسه تموم شد! من رفتم دنبال ناهار؛ تعمیرگاه آزاد شد!")
        save_game()
    else:
        show_character_dialogue("مرغ: من دیگه مدیرعامل نیستم؛ فقط مشاور افتخاری دونه‌ها هستم!")


func _restore_chicken_story_state() -> void:
    if story_chicken == null:
        return
    story_chicken.visible = chicken_story_stage != 5
    story_neighbor.visible = chicken_story_stage < 5
    if chicken_story_stage == 0 or chicken_story_stage == 1:
        story_chicken.position = Vector3(-9.0, 0.0, 15.0)
        story_neighbor.position = Vector3(-12.0, 0.0, 15.0)
    elif chicken_story_stage >= 2:
        story_chicken.position = Vector3(-19.0, 0.0, -10.0)
        story_neighbor.position = Vector3(-30.0, 0.0, -8.0)
    if chicken_story_stage == 5:
        story_chicken.position = Vector3(-30.0, 0.0, -12.0)
    if corn_pickup_visual:
        corn_pickup_visual.visible = chicken_story_stage < 3

func _update_chicken_story(delta: float) -> void:
    if chicken_story_stage == 1 and story_chicken and story_neighbor:
        # Keep the chase on the west-side grass, never across the main road.
        var garage_target := Vector3(-19.0, 0.0, -10.0)
        var chicken_waypoint := Vector3(-9.0, 0.0, -10.0)
        if story_chicken.position.z > -10.15:
            story_chicken.position = story_chicken.position.move_toward(chicken_waypoint, delta * 3.2)
        else:
            story_chicken.position = story_chicken.position.move_toward(garage_target, delta * 3.2)
        story_neighbor.position = story_neighbor.position.move_toward(Vector3(-30.0, 0.0, -8.0), delta * 2.8)
        if story_neighbor.position.distance_to(Vector3(-30.0, 0.0, -8.0)) > 0.35:
            story_neighbor.look_at(Vector3(-30.0, story_neighbor.position.y, -8.0), Vector3.UP)
        if story_chicken.position.distance_to(garage_target) < 0.12:
            chicken_story_stage = 2
            show_character_dialogue("مرغ: از حالا من رئیس تعمیرگاهم! همه باید با اجازهٔ من وارد بشن!\nهمسایه: من دیگه دنبالش نمیام؛ خودت باهاش کنار بیا!")
            save_game()
    elif chicken_story_stage == 6 and story_chicken:
        story_chicken.position = story_chicken.position.move_toward(Vector3(-30.0, 0.0, -12.0), delta * 3.0)
        if story_chicken.position.x < -29.5:
            chicken_story_stage = 5
            story_step = 0
            show_character_dialogue("حاجی آچار: بالاخره تعمیرگاه آزاد شد! حالا بریم سراغ ماشینت.\nمرغ: استعفام موقتیه؛ مدیریت دونه‌ها با منه!")
            save_game()

func repair_car() -> void:
    var cars := get_tree().get_nodes_in_group("drivable_car")
    if cars.is_empty():
        show_message("ماشینی برای تعمیر پیدا نشد.")
        return
    var car := cars[0]
    if car_under_repair != null:
        if repair_timer > 0.0:
            show_message("تعمیرکار هنوز مشغول تعمیر ماشینت است.")
        else:
            car_under_repair.condition = 100.0
            car_under_repair = null
            show_message("ماشین تعمیرشده را تحویل گرفتی.")
            _refresh_hud()
            save_game()
    elif car.condition >= 100.0:
        show_message("ماشین سالم است و نیازی به تعمیر ندارد.")
    elif money < 40:
        show_message("برای تعمیر ماشین ۴۰ سکه لازم داری.")
    else:
        money -= 40
        car_under_repair = car
        repair_timer = 20.0
        last_repair_second = 20
        show_message("ماشین را به تعمیرکار تحویل دادی. ۲۰ ثانیه صبر کن؛ تعمیر فوری نیست.")
    _refresh_hud()
    save_game()


func _make_town_people() -> void:
    # Three lightweight, detailed 3D villagers with distinct clothes and faces.
    _make_person("ShopCustomer", Vector3(20.0, 0.0, -1.0), Color(0.22, 0.38, 0.72), Color(0.16, 0.18, 0.22), Color(0.76, 0.55, 0.40), Color(0.12, 0.075, 0.045))
    _make_person("VillageResident", Vector3(-10.0, 0.0, 24.0), Color(0.58, 0.25, 0.16), Color(0.25, 0.22, 0.18), Color(0.86, 0.66, 0.50), Color(0.28, 0.16, 0.08))
    _make_person("CityResident", Vector3(43.0, 0.0, 17.0), Color(0.20, 0.48, 0.34), Color(0.12, 0.16, 0.20), Color(0.66, 0.46, 0.34), Color(0.06, 0.045, 0.035))
    _make_person("FarmWorker", Vector3(13.0, 0.0, 19.0), Color(0.72, 0.30, 0.12), Color(0.18, 0.22, 0.24), Color(0.72, 0.50, 0.34), Color(0.16, 0.10, 0.06))
    _make_person("TownShopper", Vector3(35.0, 0.0, 8.0), Color(0.48, 0.22, 0.52), Color(0.22, 0.24, 0.32), Color(0.88, 0.68, 0.52), Color(0.20, 0.12, 0.08))

func _make_person(person_name: String, person_position: Vector3, shirt_color: Color, pants_color: Color, skin_color: Color, hair_color: Color) -> void:
    var person := Node3D.new()
    person.name = person_name
    person.position = person_position
    var shirt_mat := StandardMaterial3D.new()

    shirt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shirt_mat.albedo_color = shirt_color
    shirt_mat.roughness = 0.88
    var pants_mat := StandardMaterial3D.new()

    pants_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    pants_mat.albedo_color = pants_color
    pants_mat.roughness = 0.92
    var skin_mat := StandardMaterial3D.new()

    skin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    skin_mat.albedo_color = skin_color
    skin_mat.roughness = 0.9
    var hair_mat := StandardMaterial3D.new()

    hair_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hair_mat.albedo_color = hair_color
    hair_mat.roughness = 0.95

    var torso := MeshInstance3D.new()
    torso.name = "Torso"
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.31
    torso_mesh.height = 0.88
    torso.mesh = torso_mesh
    torso.position = Vector3(0, 1.12, 0)
    torso.material_override = shirt_mat
    person.add_child(torso)

    var neck := MeshInstance3D.new()
    var neck_mesh := CylinderMesh.new()
    neck_mesh.top_radius = 0.105
    neck_mesh.bottom_radius = 0.12
    neck_mesh.height = 0.18
    neck.mesh = neck_mesh
    neck.position = Vector3(0, 1.62, 0)
    neck.material_override = skin_mat
    person.add_child(neck)

    var head := MeshInstance3D.new()
    head.name = "Head"
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.255
    head_mesh.height = 0.52
    head.mesh = head_mesh
    head.position = Vector3(0, 1.88, 0)
    head.material_override = skin_mat
    person.add_child(head)

    var hair := MeshInstance3D.new()
    var hair_mesh := SphereMesh.new()
    hair_mesh.radius = 0.265
    hair_mesh.height = 0.30
    hair.mesh = hair_mesh
    hair.position = Vector3(0, 2.06, -0.025)
    hair.material_override = hair_mat
    person.add_child(hair)

    var eye_mat := StandardMaterial3D.new()


    eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    eye_mat.albedo_color = Color(0.035, 0.025, 0.02)
    for side in [-1.0, 1.0]:
        var arm := MeshInstance3D.new()
        arm.name = "ArmLeft" if side < 0.0 else "ArmRight"
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.105
        arm_mesh.height = 0.70
        arm.mesh = arm_mesh
        arm.position = Vector3(side * 0.38, 1.10, 0.015)
        arm.rotation.z = side * -0.12
        arm.material_override = shirt_mat
        person.add_child(arm)

        var hand := MeshInstance3D.new()
        var hand_mesh := SphereMesh.new()
        hand_mesh.radius = 0.105
        hand_mesh.height = 0.19
        hand.mesh = hand_mesh
        hand.position = Vector3(side * 0.40, 0.69, 0.02)
        hand.material_override = skin_mat
        person.add_child(hand)

        var leg := MeshInstance3D.new()
        leg.name = "LegLeft" if side < 0.0 else "LegRight"
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.14
        leg_mesh.height = 0.78
        leg.mesh = leg_mesh
        leg.position = Vector3(side * 0.16, 0.38, 0.0)
        leg.material_override = pants_mat
        person.add_child(leg)

        var shoe := MeshInstance3D.new()
        var shoe_mesh := BoxMesh.new()
        shoe_mesh.size = Vector3(0.28, 0.14, 0.40)
        shoe.mesh = shoe_mesh
        shoe.position = Vector3(side * 0.16, 0.08, -0.055)
        shoe.material_override = hair_mat
        person.add_child(shoe)

        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.027
        eye_mesh.height = 0.05
        eye.mesh = eye_mesh
        eye.position = Vector3(side * 0.085, 1.92, -0.225)
        eye.material_override = eye_mat
        person.add_child(eye)

    var nose := MeshInstance3D.new()
    var nose_mesh := SphereMesh.new()
    nose_mesh.radius = 0.045
    nose_mesh.height = 0.075
    nose.mesh = nose_mesh
    nose.position = Vector3(0, 1.84, -0.25)
    nose.material_override = skin_mat
    person.add_child(nose)

    var belt := MeshInstance3D.new()
    var belt_mesh := BoxMesh.new()
    belt_mesh.size = Vector3(0.52, 0.075, 0.34)
    belt.mesh = belt_mesh
    belt.position = Vector3(0, 0.78, 0)
    belt.material_override = hair_mat
    person.add_child(belt)

    # Give each villager a visibly different outfit silhouette and accessories.
    if person_name == "ShopCustomer":
        # Casual zip jacket, light shirt panel and shoulder stripe.
        _detail_box(person, Vector3(0.12, 0.62, 0.48), Vector3(-0.17, 1.12, -0.245), Color(0.12, 0.22, 0.42))
        _detail_box(person, Vector3(0.035, 0.58, 0.025), Vector3(0.0, 1.12, -0.255), Color(0.86, 0.84, 0.72))
        _detail_box(person, Vector3(0.52, 0.07, 0.025), Vector3(0.0, 1.36, -0.25), Color(0.92, 0.72, 0.22))
    elif person_name == "VillageResident":
        # Work vest, neck scarf and broad-brimmed rural hat.
        _detail_box(person, Vector3(0.48, 0.68, 0.06), Vector3(0.0, 1.12, -0.255), Color(0.28, 0.34, 0.18))
        _detail_box(person, Vector3(0.32, 0.16, 0.12), Vector3(0.0, 1.55, -0.12), Color(0.82, 0.72, 0.42))
        var hat_brim := MeshInstance3D.new()
        var brim_mesh := CylinderMesh.new()
        brim_mesh.top_radius = 0.36
        brim_mesh.bottom_radius = 0.36
        brim_mesh.height = 0.055
        hat_brim.mesh = brim_mesh
        hat_brim.position = Vector3(0, 2.13, 0)
        hat_brim.material_override = hair_mat
        person.add_child(hat_brim)
        var hat_top := MeshInstance3D.new()
        var top_mesh := CylinderMesh.new()
        top_mesh.top_radius = 0.22
        top_mesh.bottom_radius = 0.25
        top_mesh.height = 0.20
        hat_top.mesh = top_mesh
        hat_top.position = Vector3(0, 2.24, 0)
        hat_top.material_override = hair_mat
        person.add_child(hat_top)
    elif person_name == "FarmWorker":
        # A high-visibility farm jacket, reflective bands and a practical cap.
        _detail_box(person, Vector3(0.50, 0.64, 0.07), Vector3(0.0, 1.12, -0.255), Color(0.92, 0.40, 0.08))
        _detail_box(person, Vector3(0.52, 0.065, 0.035), Vector3(0.0, 1.22, -0.30), Color(0.92, 0.82, 0.42))
        _detail_box(person, Vector3(0.52, 0.065, 0.035), Vector3(0.0, 0.98, -0.30), Color(0.92, 0.82, 0.42))
        var work_cap := MeshInstance3D.new()
        var work_cap_mesh := CylinderMesh.new()
        work_cap_mesh.top_radius = 0.18
        work_cap_mesh.bottom_radius = 0.23
        work_cap_mesh.height = 0.13
        work_cap.mesh = work_cap_mesh
        work_cap.position = Vector3(0, 2.13, 0)
        work_cap.material_override = shirt_mat
        person.add_child(work_cap)
    elif person_name == "TownShopper":
        # Purple cardigan, pale collar and a small cross-body bag.
        _detail_box(person, Vector3(0.58, 0.72, 0.08), Vector3(0.0, 1.10, -0.25), Color(0.34, 0.14, 0.40))
        _detail_box(person, Vector3(0.20, 0.18, 0.035), Vector3(0.0, 1.48, -0.30), Color(0.92, 0.86, 0.70))
        _detail_box(person, Vector3(0.075, 0.62, 0.055), Vector3(0.19, 1.12, -0.33), Color(0.12, 0.10, 0.09))
        _detail_box(person, Vector3(0.25, 0.26, 0.16), Vector3(0.34, 0.83, -0.02), Color(0.62, 0.40, 0.18))
    else:
        # City resident wears a dark coat with a bright tie and shoulder bag.
        _detail_box(person, Vector3(0.58, 0.78, 0.10), Vector3(0.0, 1.10, -0.235), Color(0.10, 0.20, 0.19))
        _detail_box(person, Vector3(0.09, 0.42, 0.035), Vector3(0.0, 1.22, -0.30), Color(0.76, 0.25, 0.16))
        _detail_box(person, Vector3(0.24, 0.32, 0.16), Vector3(0.43, 0.91, 0.06), Color(0.48, 0.30, 0.12))
        _detail_box(person, Vector3(0.07, 0.42, 0.07), Vector3(0.35, 1.10, 0.02), Color(0.28, 0.17, 0.08))
    var idle_animation := Node.new()
    idle_animation.name = "IdleAnimation"
    idle_animation.set_script(PERSON_ANIMATION_SCRIPT)
    person.add_child(idle_animation)
    add_child(person)

func _make_mechanic() -> void:
    var npc := Node3D.new()
    npc.name = "GarageMechanic"
    npc.position = Vector3(-19, 0, -5)
    npc.set_meta("kind", "mechanic")
    npc.add_to_group("world_interactables")
    var body := MeshInstance3D.new()
    var body_mesh := CapsuleMesh.new()
    body_mesh.radius = 0.38
    body_mesh.height = 1.15
    body.mesh = body_mesh
    body.position.y = 0.85
    var body_mat := StandardMaterial3D.new()

    body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    body_mat.albedo_color = Color(0.16, 0.24, 0.62)
    body.material_override = body_mat
    npc.add_child(body)
    # Tailored work clothes, arms, hands, trousers and boots for a clearer 3D human silhouette.
    var shirt := MeshInstance3D.new()
    var shirt_mesh := BoxMesh.new()
    shirt_mesh.size = Vector3(0.78, 0.72, 0.46)
    shirt.mesh = shirt_mesh
    shirt.position = Vector3(0, 1.02, 0)
    shirt.material_override = body_mat
    npc.add_child(shirt)
    var pants_mat := StandardMaterial3D.new()

    pants_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    pants_mat.albedo_color = Color(0.12, 0.15, 0.20)
    var hand_mat := StandardMaterial3D.new()

    hand_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hand_mat.albedo_color = Color(0.78, 0.58, 0.42)
    for side in [-1.0, 1.0]:
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.13
        arm_mesh.height = 0.78
        arm.mesh = arm_mesh
        arm.position = Vector3(side * 0.48, 1.02, 0.02)
        arm.rotation.z = side * -0.16
        arm.material_override = body_mat
        npc.add_child(arm)
        var hand := MeshInstance3D.new()
        var hand_mesh := SphereMesh.new()
        hand_mesh.radius = 0.13
        hand_mesh.height = 0.25
        hand.mesh = hand_mesh
        hand.position = Vector3(side * 0.51, 0.58, 0.02)
        hand.material_override = hand_mat
        npc.add_child(hand)
        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.16
        leg_mesh.height = 0.72
        leg.mesh = leg_mesh
        leg.position = Vector3(side * 0.19, 0.35, 0.0)
        leg.material_override = pants_mat
        npc.add_child(leg)
        var boot := MeshInstance3D.new()
        var boot_mesh := BoxMesh.new()
        boot_mesh.size = Vector3(0.30, 0.16, 0.42)
        boot.mesh = boot_mesh
        boot.position = Vector3(side * 0.19, 0.08, -0.06)
        boot.material_override = pants_mat
        npc.add_child(boot)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.27
    head_mesh.height = 0.54
    head.mesh = head_mesh
    head.position = Vector3(0, 1.58, 0)
    var head_mat := StandardMaterial3D.new()

    head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    head_mat.albedo_color = Color(0.78, 0.58, 0.42)
    head.material_override = head_mat
    npc.add_child(head)
    var cap := MeshInstance3D.new()
    var cap_mesh := BoxMesh.new()
    cap_mesh.size = Vector3(0.58, 0.12, 0.58)
    cap.mesh = cap_mesh
    cap.position = Vector3(0, 1.88, 0)
    cap.material_override = body_mat
    npc.add_child(cap)
    var name_tag := Label3D.new()
    name_tag.text = "حاجی آچار"
    name_tag.position = Vector3(0, 2.45, 0)
    name_tag.font_size = 48
    name_tag.pixel_size = 0.012
    name_tag.modulate = Color(1.0, 0.86, 0.42)
    npc.add_child(name_tag)

    # Mechanic workbench
    var bench := MeshInstance3D.new()
    var bench_mesh := BoxMesh.new()
    bench_mesh.size = Vector3(2.2, 0.16, 0.85)
    bench.mesh = bench_mesh
    bench.position = Vector3(1.7, 0.9, 0.0)
    var wood_mat := StandardMaterial3D.new()

    wood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    wood_mat.albedo_color = Color(0.34, 0.20, 0.11)
    bench.material_override = wood_mat
    npc.add_child(bench)

    for leg_x in [0.85, 2.55]:
        for leg_z in [-0.28, 0.28]:
            var leg := MeshInstance3D.new()
            var leg_mesh := BoxMesh.new()
            leg_mesh.size = Vector3(0.12, 0.85, 0.12)
            leg.mesh = leg_mesh
            leg.position = Vector3(leg_x, 0.42, leg_z)
            leg.material_override = wood_mat
            npc.add_child(leg)

    var toolbox := MeshInstance3D.new()
    var toolbox_mesh := BoxMesh.new()
    toolbox_mesh.size = Vector3(0.55, 0.38, 0.35)
    toolbox.mesh = toolbox_mesh
    toolbox.position = Vector3(1.5, 1.16, 0.0)
    var tool_mat := StandardMaterial3D.new()

    tool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tool_mat.albedo_color = Color(0.72, 0.12, 0.08)
    toolbox.material_override = tool_mat
    npc.add_child(toolbox)

    # Overhead workshop lamp with a soft local light.
    var lamp := MeshInstance3D.new()
    var lamp_mesh := BoxMesh.new()
    lamp_mesh.size = Vector3(0.9, 0.12, 0.32)
    lamp.mesh = lamp_mesh
    lamp.position = Vector3(1.7, 2.45, 0.0)
    var lamp_mat := StandardMaterial3D.new()

    lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lamp_mat.albedo_color = Color(0.92, 0.82, 0.54)
    lamp_mat.emission_enabled = true
    lamp_mat.emission = Color(0.85, 0.72, 0.42)
    lamp_mat.emission_energy_multiplier = 0.65
    lamp.material_override = lamp_mat
    npc.add_child(lamp)

    add_child(npc)

func refuel_car() -> void:
    var cars := get_tree().get_nodes_in_group("drivable_car")
    if cars.is_empty():
        show_message("ماشینی برای سوخت‌گیری پیدا نشد.")
        return
    var car := cars[0]
    if car.fuel >= 100.0:
        show_message("باک ماشین پر است.")
    elif money < 25:
        show_message("برای خرید بنزین ۲۵ سکه لازم داری.")
    else:
        money -= 25
        car.fuel = 100.0
        show_message("باک ماشین پر شد؛ ۲۵ سکه پرداخت کردی.")
    _refresh_hud()
    save_game()

func _make_gas_station() -> void:
    # Small roadside fuel stop, separate from the repair garage.
    _box(self, Vector3(13, 0.25, 10), Vector3(25, 0.05, 25), Color(0.28, 0.29, 0.3))
    _box(self, Vector3(10, 0.35, 7), Vector3(25, 3.2, 25), Color(0.82, 0.12, 0.08))
    for x in [21.0, 29.0]:
        for z in [22.5, 27.5]:
            _box(self, Vector3(0.25, 3.0, 0.25), Vector3(x, 1.65, z), Color(0.78, 0.78, 0.74))
    _box(self, Vector3(1.2, 1.8, 0.9), Vector3(25, 1.0, 27.8), Color(0.88, 0.88, 0.82))
    _box(self, Vector3(0.9, 0.45, 0.12), Vector3(25, 1.45, 27.32), Color(0.12, 0.22, 0.28))
    _box(self, Vector3(0.12, 1.0, 0.12), Vector3(25.55, 1.0, 27.65), Color(0.12, 0.12, 0.12))
