extends Node3D

const HumanVisualScript := preload("res://scripts/characters/player_human_visual.gd")
var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	var actor := CharacterBody3D.new()
	add_child(actor)
	var visual := Node3D.new()
	visual.set_script(HumanVisualScript)
	actor.add_child(visual)
	await get_tree().process_frame
	_expect(visual.get_node_or_null("Torso") is MeshInstance3D, "human torso is built")
	_expect(visual.get_node_or_null("Head") is MeshInstance3D, "human head is built")
	_expect(visual.get_node_or_null("Hair") is MeshInstance3D, "hair detail is built")
	_expect(visual.get_node_or_null("LeftArm/UpperArm") is MeshInstance3D, "left arm hierarchy exists")
	_expect(visual.get_node_or_null("RightArm/Forearm") is MeshInstance3D, "right arm hierarchy exists")
	_expect(visual.get_node_or_null("LeftLeg/Thigh") is MeshInstance3D, "left leg hierarchy exists")
	_expect(visual.get_node_or_null("RightLeg/Shoe") is MeshInstance3D, "right shoe is built")
	_expect(visual.get_node_or_null("EyeLeft") is MeshInstance3D and visual.get_node_or_null("EyeRight") is MeshInstance3D, "face details are built")
	print("[player-human] checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("[player-human] FAIL " + failure)
	print("RESULT: " + ("PASS" if failures.is_empty() and checks == 8 else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == 8 else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	print("[player-human] %s %s" % ["PASS" if condition else "FAIL", label])
	if not condition:
		failures.append(label)
