extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const CAR_SCRIPT = preload("res://scripts/car.gd")

var player
var status_label: Label
var money := 120
var day := 1

func _ready() -> void:
    _make_environment()
    _make_ground()
    _make_road()
    _make_buildings()
    _make_trees()
    _make_track()
    _make_player()
    _make_car(Vector3(5, 0.8, 2))
    _make_ui()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_environment() -> void:
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72, 0.78, 0.86)
    env.ambient_light_energy = 0.8
    world_env.environment = env
    add_child(world_env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -30, 0)
    sun.light_energy = 1.15
    add_child(sun)

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.position = pos
    var mesh := MeshInstance3D.new()
    var shape_mesh := BoxMesh.new()
    shape_mesh.size = size
    mesh.mesh = shape_mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.92
    mesh.material_override = mat
    body.add_child(mesh)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    parent.add_child(body)
    return body

func _make_ground() -> void:
    _box(self, Vector3(150, 0.5, 150), Vector3(0, -0.3, 0), Color(0.25, 0.42, 0.20))

func _make_road() -> void:
    _box(self, Vector3(12, 0.12, 100), Vector3(0, 0.02, 0), Color(0.12, 0.13, 0.14))
    for z in range(-46, 50, 8):
        _box(self, Vector3(0.22, 0.03, 3.2), Vector3(0, 0.1, z), Color(0.92, 0.88, 0.68))
    _box(self, Vector3(32, 0.12, 7), Vector3(25, 0.03, -24), Color(0.13, 0.14, 0.15))

func _make_buildings() -> void:
    _building(Vector3(-16, 0, 7), Vector3(12, 6, 10), Color(0.72, 0.55, 0.35), "HOME")
    _building(Vector3(17, 0, -8), Vector3(11, 5, 9), Color(0.72, 0.68, 0.48), "SHOP")
    _building(Vector3(-19, 0, -13), Vector3(15, 5, 12), Color(0.42, 0.44, 0.46), "GARAGE")

func _building(pos: Vector3, size: Vector3, color: Color, _kind: String) -> void:
    _box(self, size, pos + Vector3(0, size.y * 0.5, 0), color)
    var roof := _box(self, Vector3(size.x + 1, 0.5, size.z + 1), pos + Vector3(0, size.y + 0.2, 0), Color(0.28, 0.16, 0.12))
    roof.rotation_degrees.y = 0
    _box(self, Vector3(1.7, 2.8, 0.15), pos + Vector3(0, 1.4, size.z * 0.5 + 0.08), Color(0.22, 0.14, 0.09))

func _make_trees() -> void:
    for i in range(24):
        var x := float((i * 17) % 70) - 35.0
        var z := float((i * 23) % 90) - 45.0
        if abs(x) < 9 or (abs(x + 16) < 9 and abs(z - 7) < 9):
            continue
        var trunk := _box(self, Vector3(0.7, 3.2, 0.7), Vector3(x, 1.6, z), Color(0.28, 0.16, 0.08))
        var crown := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 2.2
        sphere.height = 4.4
        crown.mesh = sphere
        crown.position = Vector3(x, 4.3, z)
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.12, 0.32, 0.12)
        crown.material_override = mat
        add_child(crown)

func _make_track() -> void:
    _box(self, Vector3(38, 0.1, 5), Vector3(28, 0.02, -24), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(5, 0.1, 28), Vector3(44, 0.02, -10), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(38, 0.1, 5), Vector3(28, 0.02, 4), Color(0.22, 0.22, 0.22))
    _box(self, Vector3(5, 0.1, 28), Vector3(12, 0.02, -10), Color(0.22, 0.22, 0.22))

func _make_player() -> void:
    player = CharacterBody3D.new()
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(-5, 1.2, 0)
    add_child(player)

func _make_car(pos: Vector3) -> void:
    var car := CharacterBody3D.new()
    car.set_script(CAR_SCRIPT)
    car.position = pos
    add_child(car)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    status_label = Label.new()
    status_label.position = Vector2(18, 18)
    status_label.add_theme_font_size_override("font_size", 22)
    status_label.text = "My Life Garage  |  پول: 120  |  روز: 1\nWASD حرکت  •  موس نگاه  •  E تعامل  •  F رانندگی  •  Esc آزادکردن موس"
    layer.add_child(status_label)
    var help := Label.new()
    help.position = Vector2(18, 90)
    help.text = "به گاراژ، خانه و فروشگاه سر بزن. پیست مسابقه در شرق روستا است."
    layer.add_child(help)

func earn_money(amount: int) -> void:
    money += amount
    status_label.text = "My Life Garage  |  پول: %d  |  روز: %d\nWASD حرکت  •  موس نگاه  •  E تعامل  •  F رانندگی" % [money, day]
