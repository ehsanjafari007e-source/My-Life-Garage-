extends Node

# Very lightweight procedural idle animation for village characters.
var phase := 0.0
var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var torso_home := Vector3.ZERO
var head_home := Vector3.ZERO
var arm_home: Array[Vector3] = []
var leg_home: Array[Vector3] = []

func _ready() -> void:
    var actor := get_parent() as Node3D
    if actor == null:
        set_process(false)
        return
    torso = actor.get_node_or_null("Torso") as Node3D
    head = actor.get_node_or_null("Head") as Node3D
    if torso:
        torso_home = torso.position
    if head:
        head_home = head.rotation
    for node_name in ["ArmLeft", "ArmRight"]:
        var limb := actor.get_node_or_null(node_name) as Node3D
        if limb:
            arms.append(limb)
            arm_home.append(limb.rotation)
    for node_name in ["LegLeft", "LegRight"]:
        var limb := actor.get_node_or_null(node_name) as Node3D
        if limb:
            legs.append(limb)
            leg_home.append(limb.rotation)

func _process(delta: float) -> void:
    phase += delta
    var idle_breath := sin(phase * 1.7)
    if torso:
        torso.position.y = torso_home.y + idle_breath * 0.012
    if head:
        head.rotation = head_home + Vector3(sin(phase * 0.8) * 0.018, sin(phase * 0.55) * 0.045, 0.0)
    for i in range(arms.size()):
        var side := -1.0 if i == 0 else 1.0
        arms[i].rotation = arm_home[i] + Vector3(0.0, 0.0, sin(phase * 1.25 + side) * 0.035)
    for i in range(legs.size()):
        legs[i].rotation = leg_home[i] + Vector3(sin(phase * 1.1 + float(i)) * 0.012, 0.0, 0.0)
