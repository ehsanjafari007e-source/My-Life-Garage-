extends Node3D

@export_enum("cow", "chicken") var animal_type := "cow"
@export var wander_speed := 0.65
@export var roam_radius := 7.0

var home_position := Vector3.ZERO
var move_direction := Vector3.FORWARD
var turn_timer := 0.0

func _ready() -> void:
    home_position = position
    _build_animal()
    _choose_direction()

func _process(delta: float) -> void:
    turn_timer -= delta
    if turn_timer <= 0.0:
        _choose_direction()
    var next_position := position + move_direction * wander_speed * delta
    var offset := next_position - home_position
    if Vector2(offset.x, offset.z).length() > roam_radius:
        move_direction = Vector3(-offset.x, 0.0, -offset.z).normalized()
    else:
        position = next_position
    if move_direction.length() > 0.1:
        rotation.y = lerp_angle(rotation.y, atan2(-move_direction.x, -move_direction.z), delta * 3.0)

func _choose_direction() -> void:
    var angle := randf_range(-PI, PI)
    move_direction = Vector3(sin(angle), 0.0, cos(angle)).normalized()
    turn_timer = randf_range(2.0, 5.0)

func _mesh_sphere(size: Vector3, pos: Vector3, color: Color) -> void:
    var part := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    part.mesh = mesh
    part.scale = size
    part.position = pos
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.roughness = 0.9
    part.material_override = mat
    add_child(part)

func _mesh_box(size: Vector3, pos: Vector3, color: Color) -> void:
    var part := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    part.mesh = mesh
    part.position = pos
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.roughness = 0.9
    part.material_override = mat
    add_child(part)

func _build_animal() -> void:
    if animal_type == "chicken":
        _mesh_sphere(Vector3(0.55, 0.48, 0.7), Vector3(0, 0.55, 0), Color(0.88, 0.82, 0.65))
        _mesh_sphere(Vector3(0.32, 0.34, 0.32), Vector3(0, 0.72, -0.34), Color(0.92, 0.86, 0.72))
        _mesh_box(Vector3(0.12, 0.1, 0.2), Vector3(0, 0.65, -0.58), Color(0.85, 0.35, 0.08))
        for x in [-0.16, 0.16]:
            _mesh_box(Vector3(0.07, 0.28, 0.07), Vector3(x, 0.18, 0), Color(0.75, 0.38, 0.08))
    else:
        _mesh_sphere(Vector3(1.35, 0.85, 1.8), Vector3(0, 0.95, 0), Color(0.82, 0.79, 0.7))
        _mesh_sphere(Vector3(0.62, 0.62, 0.65), Vector3(0, 1.1, -0.95), Color(0.84, 0.81, 0.73))
        _mesh_sphere(Vector3(0.26, 0.18, 0.2), Vector3(0, 0.98, -1.35), Color(0.72, 0.45, 0.42))
        for x in [-0.42, 0.42]:
            _mesh_box(Vector3(0.32, 0.35, 0.55), Vector3(x, 1.05, 0.05), Color(0.2, 0.18, 0.16))
        for x in [-0.42, 0.42]:
            for z in [-0.55, 0.55]:
                _mesh_box(Vector3(0.18, 0.65, 0.18), Vector3(x, 0.33, z), Color(0.48, 0.36, 0.28))
