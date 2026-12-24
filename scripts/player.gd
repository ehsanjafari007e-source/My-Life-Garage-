extends CharacterBody3D

const SPEED := 5.2
const JUMP_VELOCITY := 4.2
var look_sensitivity := 0.0022
var camera: Camera3D
var pitch := 0.0
var active_car: Node3D
var camera_base_position := Vector3(0, 1.58, 0)
var camera_bob_time := 0.0
var mobile_move_vector := Vector2.ZERO

func _ready() -> void:
    var capsule := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.38
    shape.height = 1.8
    capsule.shape = shape
    capsule.position.y = 0.9
    add_child(capsule)
    camera = Camera3D.new()
    camera.position = camera_base_position
    camera.current = true
    add_child(camera)

func _process(delta: float) -> void:
    if camera == null or active_car != null:
        return
    var horizontal_speed := Vector2(velocity.x, velocity.z).length()
    if is_on_floor() and horizontal_speed > 0.35:
        camera_bob_time += delta * clampf(horizontal_speed * 1.8, 3.0, 10.0)
        camera.position = camera_base_position + Vector3(0.0, sin(camera_bob_time * 2.0) * 0.025, cos(camera_bob_time) * 0.012)
    else:
        camera_bob_time = 0.0
        camera.position = camera.position.lerp(camera_base_position, minf(1.0, delta * 8.0))

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        apply_touch_look(event.relative)
    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if event.is_action_pressed("interact"):
        _interact()
    if event.is_action_pressed("drive"):
        toggle_drive_now()
    if active_car != null and event.is_action_pressed("engine_toggle"):
        active_car.toggle_engine()
    if active_car != null and event.is_action_pressed("gear_up"):
        active_car.shift_gear(1)
    if active_car != null and event.is_action_pressed("gear_down"):
        active_car.shift_gear(-1)

func apply_touch_look(delta: Vector2) -> void:
    rotate_y(-delta.x * look_sensitivity)
    pitch = clamp(pitch - delta.y * look_sensitivity, -1.35, 1.35)
    camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
    if active_car != null:
        return
    if not is_on_floor():
        velocity.y -= 18.0 * delta
    elif Input.is_action_just_pressed("jump"):
        velocity.y = JUMP_VELOCITY
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    # Read the virtual joystick directly for reliable Android touch movement.
    if mobile_move_vector.length() > 0.1:
        input_dir = mobile_move_vector
    var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)

    # Small step assist: lift over low curbs/thresholds instead of getting stuck.
    var horizontal_motion := Vector3(velocity.x, 0.0, velocity.z) * delta
    var stepped := false
    if is_on_floor() and horizontal_motion.length() > 0.001 and test_move(global_transform, horizontal_motion):
        var step_height := 0.38
        var raised := global_transform.translated(Vector3.UP * step_height)
        if not test_move(raised, horizontal_motion):
            global_position.y += step_height
            var step_collision := move_and_collide(horizontal_motion)
            if step_collision == null:
                var down_collision := move_and_collide(Vector3.DOWN * (step_height + 0.12))
                stepped = down_collision != null
            if not stepped:
                global_position.y -= step_height
    if not stepped:
        move_and_slide()

func interact_now() -> void:
    _interact()

func _interact() -> void:
    var nearest: Node3D
    var best := INF
    var actor_position: Vector3 = active_car.global_position if active_car != null else global_position
    for point in get_tree().get_nodes_in_group("world_interactables"):
        var distance := Vector2(actor_position.x, actor_position.z).distance_to(Vector2(point.global_position.x, point.global_position.z))
        var kind := str(point.get_meta("kind", ""))
        var limit := 2.4 if kind == "house_door" else (7.0 if kind == "mechanic" else 3.6)
        if distance < limit and distance < best:
            best = distance
            nearest = point
    if nearest == null:
        get_tree().current_scene.show_message("چیزی برای تعامل نزدیکت نیست.")
        return
    var root := get_tree().current_scene
    match str(nearest.get_meta("kind", "")):
        "shop":
            root.buy_snack()
        "home":
            root.rest_at_home()
        "house_door":
            root.toggle_house_door()
        "city_home":
            root.rest_at_city_home()
        "work":
            root.open_job_board()
        "job_delivery_drop":
            root.complete_job("delivery")
        "job_taxi_drop":
            root.complete_job("taxi")
        "job_repair_drop":
            root.complete_job("repair")
        "car_dealer":
            root.open_car_dealer()
        "weather":
            root.change_weather()
        "gas_station":
            root.refuel_car()
        "mechanic":
            root.talk_to_mechanic()
        "story_start":
            root.begin_chicken_chase()
        "corn_pickup":
            root.pick_up_story_corn()
        "corn_drop":
            root.place_story_corn()
        "chicken_boss":
            root.talk_to_story_chicken()
        "story":
            root.talk_to_villager()

func toggle_house_door_now() -> void:
    var nearest: Node3D
    var best := 2.4
    for point in get_tree().get_nodes_in_group("world_interactables"):
        if str(point.get_meta("kind", "")) != "house_door":
            continue
        var distance := Vector2(global_position.x, global_position.z).distance_to(Vector2(point.global_position.x, point.global_position.z))
        if distance < best:
            best = distance
            nearest = point
    var root := get_tree().current_scene
    if nearest != null:
        root.toggle_house_door()
    else:
        root.show_message("برای باز و بسته کردن در، باید نزدیک خانه باشی.")

func toggle_drive_now() -> void:
    _toggle_car()

func toggle_engine_now() -> void:
    if active_car != null:
        active_car.toggle_engine()

func shift_gear_now(direction: int) -> void:
    if active_car != null:
        active_car.shift_gear(direction)

func _toggle_car() -> void:
    if active_car != null:
        active_car.exit_driver(self)
        active_car = null
        camera.current = true
        return
    var cars := get_tree().get_nodes_in_group("drivable_car")
    var nearest: Node3D
    var best := 5.5
    for car in cars:
        var d := Vector2(global_position.x, global_position.z).distance_to(Vector2(car.global_position.x, car.global_position.z))
        if d < best:
            best = d
            nearest = car
    if nearest:
        active_car = nearest
        nearest.enter_driver(camera, self)
