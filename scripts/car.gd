extends CharacterBody3D

var driving := false
var speed := 0.0
var driver_camera: Camera3D
const ACCEL := 8.0
const MAX_SPEED := 18.0

func _ready() -> void:
    add_to_group("drivable_car")
    var body_mesh := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(2.2, 0.9, 4.2)
    body_mesh.mesh = mesh
    body_mesh.position.y = 0.8
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.68, 0.12, 0.08)
    body_mesh.material_override = mat
    add_child(body_mesh)
    var cabin := MeshInstance3D.new()
    var cabin_mesh := BoxMesh.new()
    cabin_mesh.size = Vector3(1.7, 0.7, 1.9)
    cabin.mesh = cabin_mesh
    cabin.position = Vector3(0, 1.55, -0.25)
    cabin.material_override = mat
    add_child(cabin)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(2.2, 1.4, 4.2)
    collision.shape = shape
    collision.position.y = 0.8
    add_child(collision)

func enter_driver(camera: Camera3D) -> void:
    driving = true
    driver_camera = camera
    camera.reparent(self)
    camera.position = Vector3(0, 1.55, -0.2)
    camera.rotation = Vector3.ZERO

func exit_driver() -> void:
    driving = false
    if driver_camera:
        var old_parent := get_parent()
        driver_camera.reparent(old_parent)
        driver_camera.position = Vector3(0, 1.6, 0)
        driver_camera.rotation = Vector3.ZERO

func _physics_process(delta: float) -> void:
    if not driving:
        return
    var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
    var steer := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
    speed = move_toward(speed, throttle * MAX_SPEED, ACCEL * delta)
    rotate_y(steer * delta * clamp(abs(speed) * 0.07, 0.0, 0.8))
    velocity = -global_transform.basis.z * speed
    move_and_slide()
    speed *= 0.995
