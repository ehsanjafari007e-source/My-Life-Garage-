extends CharacterBody3D

var driving := false
var speed := 0.0
var fuel := 100.0
var condition := 100.0
var engine_running := false
var gear := 0
var gears := [-1, 0, 1, 2, 3, 4]
var gear_index := 1
var clutch_pressed := false
var driver_camera: Camera3D
var wheel_nodes: Array[Node3D] = []
var steering_wheel: MeshInstance3D
var driver_door_pivot: Node3D
const ACCEL := 7.0
const MAX_SPEED := 15.0
const DRAG := 2.2

func _ready() -> void:
    add_to_group("drivable_car")
    _make_body()
    _make_wheels()
    _make_lights()
    _make_bumpers()
    _make_exterior_details()
    _make_extra_details()
    _make_interior()
    _make_finish_details()
    _make_front_face()
    _make_body_shape_details()
    _make_driver_door()

func _material(color: Color, metallic := 0.0) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()

    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.metallic = metallic
    mat.roughness = 0.42
    return mat

func _make_body() -> void:
    var body_mesh := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(2.15, 0.72, 4.0)
    body_mesh.mesh = mesh
    body_mesh.position.y = 0.85
    body_mesh.material_override = _material(Color(0.62, 0.08, 0.055), 0.25)
    add_child(body_mesh)

    var hood := MeshInstance3D.new()
    var hood_mesh := BoxMesh.new()
    hood_mesh.size = Vector3(2.05, 0.22, 1.15)
    hood.mesh = hood_mesh
    hood.position = Vector3(0, 1.27, -1.32)
    hood.material_override = _material(Color(0.72, 0.12, 0.08), 0.2)
    add_child(hood)

    var cabin := MeshInstance3D.new()
    var cabin_mesh := BoxMesh.new()
    cabin_mesh.size = Vector3(1.65, 0.72, 1.8)
    cabin.mesh = cabin_mesh
    cabin.position = Vector3(0, 1.52, 0.12)
    var cabin_glass := StandardMaterial3D.new()

    cabin_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    cabin_glass.albedo_color = Color(0.16, 0.23, 0.27, 0.22)
    cabin_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    cabin_glass.roughness = 0.2
    cabin_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
    cabin.material_override = cabin_glass
    add_child(cabin)

    var roof := MeshInstance3D.new()
    var roof_mesh := BoxMesh.new()
    roof_mesh.size = Vector3(1.62, 0.12, 1.7)
    roof.mesh = roof_mesh
    roof.position = Vector3(0, 1.92, 0.12)
    roof.material_override = _material(Color(0.56, 0.07, 0.05), 0.2)
    add_child(roof)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(2.15, 1.35, 4.0)
    collision.shape = shape
    collision.position.y = 0.95
    add_child(collision)

func _make_wheels() -> void:
    var wheel_mat := _material(Color(0.035, 0.035, 0.04))
    var rim_mat := _material(Color(0.48, 0.5, 0.53), 0.75)
    # Front wheels are kept at indices 0 and 2 for steering animation.
    for x in [-1.12, 1.12]:
        for z in [-1.28, 1.28]:
            var wheel := Node3D.new()
            wheel.position = Vector3(x, 0.38, z)
            var tire := MeshInstance3D.new()
            var cylinder := CylinderMesh.new()
            cylinder.top_radius = 0.43
            cylinder.bottom_radius = 0.43
            cylinder.height = 0.24
            tire.mesh = cylinder
            tire.rotation_degrees.z = 90
            tire.material_override = wheel_mat
            wheel.add_child(tire)

            # Raised tread blocks around the tyre shoulder: lightweight low-poly detail.
            var tread_mat := _material(Color(0.018, 0.019, 0.021))
            for tread_index in range(12):
                var angle := TAU * float(tread_index) / 12.0
                var tread := MeshInstance3D.new()
                var tread_mesh := BoxMesh.new()
                tread_mesh.size = Vector3(0.205, 0.075, 0.045)
                tread.mesh = tread_mesh
                tread.position = Vector3(0.0, cos(angle) * 0.414, sin(angle) * 0.414)
                tread.rotation.x = angle
                tread.material_override = tread_mat
                wheel.add_child(tread)

            # Sidewall bead rings give the tyre a defined edge on both sides.
            var sidewall_mat := _material(Color(0.055, 0.057, 0.06), 0.05)
            for side_offset in [-0.126, 0.126]:
                var bead := MeshInstance3D.new()
                var bead_mesh := TorusMesh.new()
                bead_mesh.inner_radius = 0.315
                bead_mesh.outer_radius = 0.34
                bead_mesh.rings = 8
                bead_mesh.ring_segments = 24
                bead.mesh = bead_mesh
                bead.position.x = side_offset
                bead.rotation.y = PI / 2.0
                bead.material_override = sidewall_mat
                wheel.add_child(bead)

            var rim := MeshInstance3D.new()
            var rim_mesh := CylinderMesh.new()
            rim_mesh.top_radius = 0.22
            rim_mesh.bottom_radius = 0.22
            rim_mesh.height = 0.255
            rim.mesh = rim_mesh
            rim.rotation_degrees.z = 90
            rim.material_override = rim_mat
            wheel.add_child(rim)
            # Five simple spokes add definition without expensive geometry.
            for spoke_index in range(5):
                var spoke := MeshInstance3D.new()
                var spoke_mesh := BoxMesh.new()
                spoke_mesh.size = Vector3(0.035, 0.25, 0.035)
                spoke.mesh = spoke_mesh
                spoke.position = Vector3(0.135, 0, 0)
                spoke.rotation.x = TAU * float(spoke_index) / 5.0
                spoke.material_override = rim_mat
                rim.add_child(spoke)
            add_child(wheel)
            wheel_nodes.append(wheel)

func _make_lights() -> void:
    for x in [-0.72, 0.72]:
        var head := MeshInstance3D.new()
        var lens := BoxMesh.new()
        lens.size = Vector3(0.42, 0.22, 0.08)
        head.mesh = lens
        head.position = Vector3(x, 1.02, -2.04)
        head.material_override = _material(Color(1.0, 0.88, 0.58), 0.1)
        add_child(head)
        var tail := MeshInstance3D.new()
        var tail_mesh := BoxMesh.new()
        tail_mesh.size = Vector3(0.38, 0.2, 0.08)
        tail.mesh = tail_mesh
        tail.position = Vector3(x, 1.02, 2.04)
        tail.material_override = _material(Color(0.7, 0.025, 0.015))
        add_child(tail)

func _make_bumpers() -> void:
    for z in [-2.08, 2.08]:
        var bumper := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(2.22, 0.18, 0.16)
        bumper.mesh = mesh
        bumper.position = Vector3(0, 0.63, z)
        bumper.material_override = _material(Color(0.22, 0.23, 0.24), 0.65)
        add_child(bumper)

func _make_exterior_details() -> void:
    var chrome := _material(Color(0.55, 0.58, 0.6), 0.72)
    var glass := StandardMaterial3D.new()

    glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glass.albedo_color = Color(0.12, 0.22, 0.27, 0.72)
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.roughness = 0.18
    # Front grille and small mirrors.
    var grille := MeshInstance3D.new()
    var grille_mesh := BoxMesh.new()
    grille_mesh.size = Vector3(0.82, 0.22, 0.07)
    grille.mesh = grille_mesh
    grille.position = Vector3(0, 0.82, -2.055)
    grille.material_override = chrome
    add_child(grille)
    for x in [-1.0, 1.0]:
        var mirror_arm := MeshInstance3D.new()
        var arm_mesh := BoxMesh.new()
        arm_mesh.size = Vector3(0.28, 0.07, 0.07)
        mirror_arm.mesh = arm_mesh
        mirror_arm.position = Vector3(x * 0.98, 1.42, -0.58)
        mirror_arm.material_override = chrome
        add_child(mirror_arm)
        var mirror := MeshInstance3D.new()
        var mirror_mesh := BoxMesh.new()
        mirror_mesh.size = Vector3(0.18, 0.2, 0.28)
        mirror.mesh = mirror_mesh
        mirror.position = Vector3(x * 1.12, 1.46, -0.58)
        mirror.material_override = chrome
        add_child(mirror)
        # Door handles on both sides.
        var handle := MeshInstance3D.new()
        var handle_mesh := BoxMesh.new()
        handle_mesh.size = Vector3(0.06, 0.07, 0.34)
        handle.mesh = handle_mesh
        handle.position = Vector3(x * 1.085, 1.12, 0.35)
        handle.material_override = chrome
        add_child(handle)
    # Windshield and rear glass add definition to the cabin.
    for z in [-0.82, 1.06]:
        var window := MeshInstance3D.new()
        var window_mesh := BoxMesh.new()
        window_mesh.size = Vector3(1.42, 0.5, 0.035)
        window.mesh = window_mesh
        window.position = Vector3(0, 1.58, z)
        window.material_override = glass
        add_child(window)


func _make_extra_details() -> void:
    var dark := _material(Color(0.07, 0.08, 0.085), 0.18)
    var chrome := _material(Color(0.62, 0.64, 0.66), 0.78)
    var red := _material(Color(0.72, 0.035, 0.02), 0.12)
    # Front and rear number plates, door seams and wheel bolts.
    for z in [-2.13, 2.13]:
        var plate := MeshInstance3D.new()
        var plate_mesh := BoxMesh.new()
        plate_mesh.size = Vector3(0.72, 0.18, 0.035)
        plate.mesh = plate_mesh
        plate.position = Vector3(0, 0.69, z)
        plate.material_override = chrome
        add_child(plate)
    for x in [-1.083, 1.083]:
        var seam := MeshInstance3D.new()
        var seam_mesh := BoxMesh.new()
        seam_mesh.size = Vector3(0.025, 0.52, 1.18)
        seam.mesh = seam_mesh
        seam.position = Vector3(x, 0.91, 0.28)
        seam.material_override = dark
        add_child(seam)
        var side_trim := MeshInstance3D.new()
        var trim_mesh := BoxMesh.new()
        trim_mesh.size = Vector3(0.035, 0.09, 2.2)
        side_trim.mesh = trim_mesh
        side_trim.position = Vector3(x * 1.005, 0.68, 0.0)
        side_trim.material_override = chrome
        add_child(side_trim)
    for x in [-0.72, 0.72]:
        var indicator := MeshInstance3D.new()
        var indicator_mesh := BoxMesh.new()
        indicator_mesh.size = Vector3(0.22, 0.10, 0.07)
        indicator.mesh = indicator_mesh
        indicator.position = Vector3(x, 0.94, -2.10)
        indicator.material_override = _material(Color(1.0, 0.55, 0.08))
        add_child(indicator)
        var rear_lamp := MeshInstance3D.new()
        var rear_mesh := BoxMesh.new()
        rear_mesh.size = Vector3(0.24, 0.12, 0.07)
        rear_lamp.mesh = rear_mesh
        rear_lamp.position = Vector3(x, 0.92, 2.10)
        rear_lamp.material_override = red
        add_child(rear_lamp)
    var exhaust := MeshInstance3D.new()
    var exhaust_mesh := CylinderMesh.new()
    exhaust_mesh.top_radius = 0.07
    exhaust_mesh.bottom_radius = 0.07
    exhaust_mesh.height = 0.42
    exhaust.mesh = exhaust_mesh
    exhaust.rotation_degrees.x = 90
    exhaust.position = Vector3(-0.58, 0.38, 2.12)
    exhaust.material_override = chrome
    add_child(exhaust)
    for wheel in wheel_nodes:
        for bolt_index in range(5):
            var angle := TAU * float(bolt_index) / 5.0
            var bolt := MeshInstance3D.new()
            var bolt_mesh := SphereMesh.new()
            bolt_mesh.radius = 0.045
            bolt_mesh.height = 0.09
            bolt.mesh = bolt_mesh
            bolt.position = Vector3(0.14, cos(angle) * 0.15, sin(angle) * 0.15)
            bolt.material_override = chrome
            wheel.add_child(bolt)


func _make_interior() -> void:
    var dash_mat := _material(Color(0.075, 0.085, 0.09))
    var seat_mat := _material(Color(0.12, 0.13, 0.14))
    var metal_mat := _material(Color(0.42, 0.44, 0.46), 0.65)
    # Dashboard sits below the driver's view, leaving the windshield clear.
    var dash := MeshInstance3D.new()
    var dash_mesh := BoxMesh.new()
    dash_mesh.size = Vector3(1.52, 0.22, 0.48)
    dash.mesh = dash_mesh
    dash.position = Vector3(0, 1.18, -0.62)
    dash.material_override = dash_mat
    add_child(dash)
    var instrument := MeshInstance3D.new()
    var instrument_mesh := BoxMesh.new()
    instrument_mesh.size = Vector3(0.62, 0.10, 0.08)
    instrument.mesh = instrument_mesh
    instrument.position = Vector3(0, 1.32, -0.66)
    instrument.material_override = metal_mat
    add_child(instrument)
    var steering := MeshInstance3D.new()
    var steering_mesh := TorusMesh.new()
    steering_mesh.inner_radius = 0.25
    steering_mesh.outer_radius = 0.31
    steering_mesh.rings = 8
    steering_mesh.ring_segments = 12
    steering.mesh = steering_mesh
    steering_wheel = steering
    steering.position = Vector3(0, 1.34, -0.28)
    steering.rotation.x = deg_to_rad(72.0)
    steering.material_override = metal_mat
    add_child(steering)
    for x in [-0.48, 0.48]:
        var seat := MeshInstance3D.new()
        var seat_mesh := BoxMesh.new()
        seat_mesh.size = Vector3(0.58, 0.72, 0.55)
        seat.mesh = seat_mesh
        seat.position = Vector3(x, 1.12, 0.52)
        seat.material_override = seat_mat
        add_child(seat)


func _make_finish_details() -> void:
    var glass := StandardMaterial3D.new()

    glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glass.albedo_color = Color(0.10, 0.20, 0.25, 0.78)
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.roughness = 0.16
    glass.cull_mode = BaseMaterial3D.CULL_DISABLED
    var trim := _material(Color(0.12, 0.13, 0.14), 0.25)
    var chrome := _material(Color(0.68, 0.70, 0.72), 0.82)
    var body_red := _material(Color(0.62, 0.08, 0.055), 0.25)

    # Side windows and narrow pillars make the cabin read as a real sedan.
    for side in [-1.0, 1.0]:
        for z in [-0.36, 0.53]:
            var side_window := MeshInstance3D.new()
            var window_mesh := BoxMesh.new()
            window_mesh.size = Vector3(0.035, 0.43, 0.72)
            side_window.mesh = window_mesh
            side_window.position = Vector3(side * 0.835, 1.57, z)
            side_window.material_override = glass
            add_child(side_window)
        for z in [-0.78, 0.02, 0.98]:
            var pillar := MeshInstance3D.new()
            var pillar_mesh := BoxMesh.new()
            pillar_mesh.size = Vector3(0.075, 0.66, 0.09)
            pillar.mesh = pillar_mesh
            pillar.position = Vector3(side * 0.84, 1.55, z)
            pillar.material_override = trim
            add_child(pillar)

    # Horizontal grille bars, badge and windshield wipers.
    for y in [0.76, 0.84, 0.92]:
        var bar := MeshInstance3D.new()
        var bar_mesh := BoxMesh.new()
        bar_mesh.size = Vector3(0.72, 0.025, 0.035)
        bar.mesh = bar_mesh
        bar.position = Vector3(0, y, -2.105)
        bar.material_override = chrome
        add_child(bar)
    var badge := MeshInstance3D.new()
    var badge_mesh := SphereMesh.new()
    badge_mesh.radius = 0.075
    badge_mesh.height = 0.045
    badge.mesh = badge_mesh
    badge.position = Vector3(0, 0.84, -2.13)
    badge.material_override = chrome
    add_child(badge)
    for x in [-0.43, 0.43]:
        var wiper := MeshInstance3D.new()
        var wiper_mesh := BoxMesh.new()
        wiper_mesh.size = Vector3(0.035, 0.025, 0.58)
        wiper.mesh = wiper_mesh
        wiper.position = Vector3(x, 1.34, -0.88)
        wiper.rotation.x = deg_to_rad(-12.0)
        wiper.material_override = trim
        add_child(wiper)

    # Subtle red wheel-arch lips and side indicator details.
    for side in [-1.0, 1.0]:
        for z in [-1.28, 1.28]:
            var arch := MeshInstance3D.new()
            var arch_mesh := BoxMesh.new()
            arch_mesh.size = Vector3(0.055, 0.12, 1.02)
            arch.mesh = arch_mesh
            arch.position = Vector3(side * 1.075, 0.64, z)
            arch.material_override = body_red
            add_child(arch)
        var side_marker := MeshInstance3D.new()
        var marker_mesh := BoxMesh.new()
        marker_mesh.size = Vector3(0.045, 0.09, 0.20)
        side_marker.mesh = marker_mesh
        side_marker.position = Vector3(side * 1.105, 0.98, -1.0)
        side_marker.material_override = _material(Color(1.0, 0.58, 0.12))
        add_child(side_marker)

    # Small rear-view mirror inside the cabin.
    var rear_mirror := MeshInstance3D.new()
    var mirror_mesh := BoxMesh.new()
    mirror_mesh.size = Vector3(0.32, 0.10, 0.07)
    rear_mirror.mesh = mirror_mesh
    rear_mirror.position = Vector3(0, 1.78, -0.72)
    rear_mirror.material_override = chrome
    add_child(rear_mirror)


func _make_body_shape_details() -> void:
    var body_red := _material(Color(0.62, 0.08, 0.055), 0.25)
    var dark := _material(Color(0.08, 0.09, 0.10), 0.18)
    var chrome := _material(Color(0.68, 0.70, 0.72), 0.72)
    # Subtle wheel-arch shoulders and lower side sills visually break up the box body.
    for side in [-1.0, 1.0]:
        for z in [-1.28, 1.28]:
            var arch := MeshInstance3D.new()
            var arch_mesh := SphereMesh.new()
            arch_mesh.radius = 0.52
            arch_mesh.height = 0.22
            arch.mesh = arch_mesh
            arch.scale = Vector3(0.22, 0.40, 0.92)
            arch.position = Vector3(side * 1.04, 0.68, z)
            arch.material_override = body_red
            add_child(arch)
        var sill := MeshInstance3D.new()
        var sill_mesh := BoxMesh.new()
        sill_mesh.size = Vector3(0.08, 0.13, 1.65)
        sill.mesh = sill_mesh
        sill.position = Vector3(side * 1.08, 0.48, 0.05)
        sill.material_override = dark
        add_child(sill)
        var chrome_strip := MeshInstance3D.new()
        var strip_mesh := BoxMesh.new()
        strip_mesh.size = Vector3(0.035, 0.035, 1.9)
        chrome_strip.mesh = strip_mesh
        chrome_strip.position = Vector3(side * 1.09, 0.77, 0.0)
        chrome_strip.material_override = chrome
        add_child(chrome_strip)
    # Two shallow hood creases give the front a more sculpted shape.
    for x in [-0.68, 0.68]:
        var crease := MeshInstance3D.new()
        var crease_mesh := BoxMesh.new()
        crease_mesh.size = Vector3(0.035, 0.018, 0.92)
        crease.mesh = crease_mesh
        crease.position = Vector3(x, 1.39, -1.34)
        crease.material_override = body_red
        add_child(crease)


func _make_front_face() -> void:
    var dark := _material(Color(0.035, 0.045, 0.05), 0.22)
    var chrome := _material(Color(0.72, 0.75, 0.78), 0.82)
    var lamp := _material(Color(1.0, 0.91, 0.68), 0.08)
    # A layered front bumper and wide grille make the car look less box-like.
    var lower := MeshInstance3D.new()
    var lower_mesh := BoxMesh.new()
    lower_mesh.size = Vector3(1.78, 0.20, 0.20)
    lower.mesh = lower_mesh
    lower.position = Vector3(0, 0.56, -2.12)
    lower.material_override = dark
    add_child(lower)
    for y in [0.72, 0.80, 0.88]:
        var grille_bar := MeshInstance3D.new()
        var bar_mesh := BoxMesh.new()
        bar_mesh.size = Vector3(0.76, 0.025, 0.035)
        grille_bar.mesh = bar_mesh
        grille_bar.position = Vector3(0, y, -2.13)
        grille_bar.material_override = chrome
        add_child(grille_bar)
    for x in [-0.82, 0.82]:
        var fog := MeshInstance3D.new()
        var fog_mesh := BoxMesh.new()
        fog_mesh.size = Vector3(0.20, 0.12, 0.07)
        fog.mesh = fog_mesh
        fog.position = Vector3(x, 0.62, -2.14)
        fog.material_override = lamp
        add_child(fog)
    var front_lip := MeshInstance3D.new()
    var lip_mesh := BoxMesh.new()
    lip_mesh.size = Vector3(1.92, 0.07, 0.24)
    front_lip.mesh = lip_mesh
    front_lip.position = Vector3(0, 0.43, -2.08)
    front_lip.material_override = dark
    add_child(front_lip)


func _make_driver_door() -> void:
    driver_door_pivot = Node3D.new()
    driver_door_pivot.position = Vector3(-1.04, 0.88, -0.42)
    add_child(driver_door_pivot)
    var panel := MeshInstance3D.new()
    var panel_mesh := BoxMesh.new()
    panel_mesh.size = Vector3(0.10, 0.66, 1.02)
    panel.mesh = panel_mesh
    panel.position = Vector3(-0.02, 0.0, 0.48)
    panel.material_override = _material(Color(0.62, 0.08, 0.055), 0.25)
    driver_door_pivot.add_child(panel)
    var window := MeshInstance3D.new()
    var window_mesh := BoxMesh.new()
    window_mesh.size = Vector3(0.045, 0.40, 0.94)
    window.mesh = window_mesh
    window.position = Vector3(-0.02, 0.52, 0.48)
    var glass := StandardMaterial3D.new()

    glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glass.albedo_color = Color(0.12, 0.22, 0.27, 0.55)
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.cull_mode = BaseMaterial3D.CULL_DISABLED
    window.material_override = glass
    driver_door_pivot.add_child(window)

func _set_driver_door(open: bool) -> void:
    if driver_door_pivot:
        driver_door_pivot.rotation.y = deg_to_rad(-68.0 if open else 0.0)

func enter_driver(camera: Camera3D, player: CharacterBody3D) -> void:
    _set_driver_door(true)
    driving = true
    driver_camera = camera
    camera.reparent(self)
    camera.position = Vector3(0, 1.58, -0.05)
    camera.rotation = Vector3.ZERO

func exit_driver(player: CharacterBody3D) -> void:
    driving = false
    _set_driver_door(false)
    if driver_camera and is_instance_valid(player):
        var exit_offset := global_transform.basis.x * 2.0 + global_transform.basis.z * 0.6
        player.global_position = global_position + exit_offset
        driver_camera.reparent(player)
        driver_camera.position = Vector3(0, 1.58, 0)
        driver_camera.rotation = Vector3.ZERO

func toggle_engine() -> void:
    if engine_running:
        engine_running = false
        speed = 0.0
    elif fuel > 0.0 and condition > 5.0:
        engine_running = true

func shift_gear(direction: int) -> void:
    if abs(speed) > 1.2:
        return
    gear_index = clampi(gear_index + direction, 0, gears.size() - 1)
    gear = gears[gear_index]

func _physics_process(delta: float) -> void:
    if not driving:
        return
    clutch_pressed = Input.is_action_pressed("clutch")
    var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
    var steer := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
    var drive_ratio := float(gear) if engine_running and not clutch_pressed else 0.0
    if fuel > 0.0 and condition > 0.0 and abs(throttle) > 0.05 and drive_ratio != 0.0:
        speed = move_toward(speed, throttle * MAX_SPEED * drive_ratio / 4.0, ACCEL * delta)
        fuel = maxf(0.0, fuel - abs(throttle) * delta * 0.22)
        condition = maxf(0.0, condition - abs(throttle) * delta * 0.015)
    elif not engine_running or fuel <= 0.0 or condition <= 0.0 or drive_ratio == 0.0:
        speed = move_toward(speed, 0.0, ACCEL * delta)
    else:
        speed = move_toward(speed, 0.0, DRAG * delta)
    rotate_y(steer * delta * clamp(abs(speed) * 0.065, 0.0, 0.72))
    velocity = -global_transform.basis.z * speed
    move_and_slide()
    for i in range(wheel_nodes.size()):
        var wheel := wheel_nodes[i]
        # The two front wheels steer; all four wheels spin with road speed.
        wheel.rotation.y = steer * 0.34 if i == 0 or i == 2 else 0.0
        wheel.rotate_x(speed * delta * 0.55)
    if steering_wheel:
        steering_wheel.rotation.z = deg_to_rad(steer * 105.0)
