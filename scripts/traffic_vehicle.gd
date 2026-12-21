extends Node3D

@export var travel_speed := 4.0
@export var start_z := -48.0
@export var end_z := 48.0
@export var direction := 1.0

func _ready() -> void:
    _build_vehicle()

func _process(delta: float) -> void:
    position.z += travel_speed * direction * delta
    if direction > 0.0 and position.z > end_z:
        position.z = start_z
    elif direction < 0.0 and position.z < start_z:
        position.z = end_z

func _part(size: Vector3, pos: Vector3, color: Color) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.55
    mesh_instance.material_override = material
    add_child(mesh_instance)

func _build_vehicle() -> void:
    var paint := Color(0.18, 0.34, 0.62)
    if name.ends_with("1"):
        paint = Color(0.68, 0.28, 0.08)
    elif name.ends_with("2"):
        paint = Color(0.58, 0.6, 0.58)
    _part(Vector3(1.65, 0.62, 3.2), Vector3(0, 0.72, 0), paint)
    _part(Vector3(1.35, 0.58, 1.45), Vector3(0, 1.28, 0.05), Color(0.12, 0.2, 0.25))
    _part(Vector3(1.72, 0.16, 0.12), Vector3(0, 0.48, -1.62), Color(0.2, 0.21, 0.22))
    _part(Vector3(1.72, 0.16, 0.12), Vector3(0, 0.48, 1.62), Color(0.2, 0.21, 0.22))
