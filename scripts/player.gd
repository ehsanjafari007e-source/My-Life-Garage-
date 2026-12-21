extends CharacterBody3D

const SPEED := 5.2
const JUMP_VELOCITY := 4.2
var look_sensitivity := 0.0022
var camera: Camera3D
var pitch := 0.0
var active_car: Node3D

func _ready() -> void:
    var capsule := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.38
    shape.height = 1.8
    capsule.shape = shape
    capsule.position.y = 0.9
    add_child(capsule)
    camera = Camera3D.new()
    camera.position = Vector3(0, 1.58, 0)
    camera.current = true
    add_child(camera)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        rotate_y(-event.relative.x * look_sensitivity)
        pitch = clamp(pitch - event.relative.y * look_sensitivity, -1.35, 1.35)
        camera.rotation.x = pitch
    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if event.is_action_pressed("interact"):
        _interact()
    if event.is_action_pressed("drive"):
        _toggle_car()

func _physics_process(delta: float) -> void:
    if active_car != null:
        global_position = active_car.global_position + Vector3(0, 2.2, 0)
        return
    if not is_on_floor():
        velocity.y -= 18.0 * delta
    else:
        if Input.is_action_just_pressed("jump"):
            velocity.y = JUMP_VELOCITY
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)
    move_and_slide()

func _interact() -> void:
    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_transform.basis.z * 4.0)
    var hit := space.intersect_ray(query)
    if hit:
        var target = hit.collider
        if target.has_method("interact"):
            target.interact()

func _toggle_car() -> void:
    if active_car != null:
        active_car.exit_driver()
        active_car = null
        camera.current = true
        return
    var cars := get_tree().get_nodes_in_group("drivable_car")
    var nearest: Node3D
    var best := 5.0
    for car in cars:
        var d := global_position.distance_to(car.global_position)
        if d < best:
            best = d
            nearest = car
    if nearest:
        active_car = nearest
        nearest.enter_driver(camera)
