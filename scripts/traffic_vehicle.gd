extends AnimatableBody3D

@export var travel_speed := 4.0
@export var start_z := -96.0
@export var end_z := 96.0
@export var direction := 1.0

var wheel_nodes: Array[Node3D] = []

func _ready() -> void:
    # A real physics collider keeps traffic from ghosting through the player.
    sync_to_physics = true
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.95, 1.75, 4.1)
    collision.shape = shape
    collision.position.y = 0.88
    add_child(collision)
    # The front of the model faces local -Z; turn it around for +Z traffic.
    rotation.y = PI if direction > 0.0 else 0.0
    _build_vehicle()

func _physics_process(delta: float) -> void:
    position.z += travel_speed * direction * delta
    for wheel in wheel_nodes:
        wheel.rotate_x(travel_speed * direction * delta * 0.9)
    if direction > 0.0 and position.z >= end_z:
        direction = -1.0
        rotation.y = 0.0
    elif direction < 0.0 and position.z <= start_z:
        direction = 1.0
        rotation.y = PI

func _part(size: Vector3, pos: Vector3, color: Color) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    var material := StandardMaterial3D.new()

    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = color
    material.roughness = 0.55
    mesh_instance.material_override = material
    add_child(mesh_instance)

func _build_vehicle() -> void:
    var variant := int(name.trim_prefix("TrafficCar")) % 3
    var paint := Color(0.18, 0.34, 0.62)
    if variant == 1:
        paint = Color(0.68, 0.28, 0.08)
    elif variant == 2:
        paint = Color(0.58, 0.6, 0.58)

    # Three lightweight silhouettes: sedan, pickup and delivery van.
    var body_length := 3.2
    var cabin_size := Vector3(1.35, 0.58, 1.45)
    var cabin_y := 1.28
    if variant == 1:
        body_length = 3.65
        cabin_size = Vector3(1.35, 0.68, 1.35)
        cabin_y = 1.32
    elif variant == 2:
        body_length = 3.5
        cabin_size = Vector3(1.42, 0.92, 2.05)
        cabin_y = 1.48

    _part(Vector3(1.65, 0.62, body_length), Vector3(0, 0.72, 0), paint)
    _part(cabin_size, Vector3(0, cabin_y, -0.05 if variant == 1 else 0.12), Color(0.12, 0.2, 0.25))

    if variant == 1:
        # Open pickup bed with raised side rails and tailgate.
        _part(Vector3(1.38, 0.10, 1.42), Vector3(0, 1.08, 1.03), Color(0.24, 0.25, 0.26))
        for x in [-0.70, 0.70]:
            _part(Vector3(0.10, 0.30, 1.48), Vector3(x, 1.25, 1.02), paint)
        _part(Vector3(1.48, 0.30, 0.10), Vector3(0, 1.25, 1.72), paint)
    elif variant == 2:
        # Tall rear cargo section gives the van a distinct boxy profile.
        _part(Vector3(1.48, 0.80, 1.25), Vector3(0, 1.40, 0.78), paint)
        _part(Vector3(1.50, 0.055, 0.055), Vector3(0, 1.05, 1.42), Color(0.20, 0.21, 0.22))

    _part(Vector3(1.72, 0.16, 0.12), Vector3(0, 0.48, -body_length * 0.5), Color(0.2, 0.21, 0.22))
    _part(Vector3(1.72, 0.16, 0.12), Vector3(0, 0.48, body_length * 0.5), Color(0.2, 0.21, 0.22))

    # Four simple dark wheels; keep the traffic meshes inexpensive.
    for x in [-0.83, 0.83]:
        for z in [-body_length * 0.31, body_length * 0.31]:
            var wheel := MeshInstance3D.new()
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.34
            wheel_mesh.bottom_radius = 0.34
            wheel_mesh.height = 0.18
            wheel.mesh = wheel_mesh
            wheel.position = Vector3(x, 0.43, z)
            wheel.rotation_degrees.z = 90
            var wheel_mat := StandardMaterial3D.new()

            wheel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            wheel_mat.albedo_color = Color(0.035, 0.04, 0.045)
            wheel_mat.roughness = 0.95
            wheel.material_override = wheel_mat
            add_child(wheel)
            wheel_nodes.append(wheel)

    for x in [-0.58, 0.58]:
        _part(Vector3(0.30, 0.16, 0.06), Vector3(x, 0.86, -body_length * 0.5 - 0.035), Color(1.0, 0.88, 0.58))
        _part(Vector3(0.26, 0.15, 0.06), Vector3(x, 0.86, body_length * 0.5 + 0.035), Color(0.72, 0.035, 0.025))

    # Distinctive front face: chrome grille, sculpted bumper and bright lamps.
    var chrome := Color(0.72, 0.75, 0.77)
    var dark_grille := Color(0.055, 0.065, 0.07)
    _part(Vector3(0.82, 0.24, 0.055), Vector3(0, 0.77, -body_length * 0.5 - 0.045), dark_grille)
    for y in [0.70, 0.78, 0.86]:
        _part(Vector3(0.68, 0.025, 0.025), Vector3(0, y, -body_length * 0.5 - 0.08), chrome)
    _part(Vector3(1.78, 0.20, 0.22), Vector3(0, 0.49, -body_length * 0.5 - 0.08), Color(0.16, 0.17, 0.18))
    for x in [-0.59, 0.59]:
        _part(Vector3(0.34, 0.19, 0.075), Vector3(x, 0.91, -body_length * 0.5 - 0.07), Color(1.0, 0.91, 0.68))
        _part(Vector3(0.16, 0.09, 0.07), Vector3(x * 1.48, 0.63, -body_length * 0.5 - 0.08), Color(1.0, 0.58, 0.12))
    _part(Vector3(0.22, 0.10, 0.065), Vector3(0, 0.87, -body_length * 0.5 - 0.09), chrome)

    # Glass, mirrors and wheel hubs make each silhouette read clearly.
    var glass := Color(0.12, 0.28, 0.36)
    var glass_y := 1.43 if variant == 2 else 1.36
    var front_glass_z := -0.05 - (1.0 if variant == 2 else 0.72)
    _part(Vector3(1.02, 0.34, 0.045), Vector3(0, glass_y, front_glass_z), glass)
    _part(Vector3(1.02, 0.28, 0.045), Vector3(0, glass_y - 0.02, body_length * 0.5 - 0.12), glass)
    for side in [-1.0, 1.0]:
        _part(Vector3(0.045, 0.30, 0.58), Vector3(side * 0.69, glass_y, -0.38), glass)
        _part(Vector3(0.045, 0.30, 0.58), Vector3(side * 0.69, glass_y, 0.38), glass)
        _part(Vector3(0.18, 0.10, 0.20), Vector3(side * 0.82, 1.20, -0.48), paint)
    for x in [-0.83, 0.83]:
        for z in [-body_length * 0.31, body_length * 0.31]:
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.17
            hub_mesh.bottom_radius = 0.17
            hub_mesh.height = 0.195
            hub.mesh = hub_mesh
            hub.position = Vector3(x * 1.015, 0.43, z)
            hub.rotation_degrees.z = 90
            var hub_mat := StandardMaterial3D.new()

            hub_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            hub_mat.albedo_color = chrome
            hub_mat.metallic = 0.55
            hub_mat.roughness = 0.35
            hub.material_override = hub_mat
            add_child(hub)

    # Vehicle-specific front identity: sedan, pickup and van.
    if variant == 0:
        _part(Vector3(0.70, 0.035, 0.03), Vector3(0, 0.99, -body_length * 0.5 - 0.085), chrome)
        _part(Vector3(0.12, 0.12, 0.035), Vector3(0, 0.82, -body_length * 0.5 - 0.09), Color(0.82, 0.82, 0.78))
    elif variant == 1:
        for x in [-0.22, 0.0, 0.22]:
            _part(Vector3(0.035, 0.20, 0.035), Vector3(x, 0.78, -body_length * 0.5 - 0.09), chrome)
        _part(Vector3(0.36, 0.055, 0.04), Vector3(0, 0.98, -body_length * 0.5 - 0.09), chrome)
    else:
        _part(Vector3(0.72, 0.045, 0.035), Vector3(0, 1.00, -body_length * 0.5 - 0.09), chrome)
        _part(Vector3(0.08, 0.18, 0.04), Vector3(0, 0.78, -body_length * 0.5 - 0.09), Color(0.12, 0.13, 0.14))

