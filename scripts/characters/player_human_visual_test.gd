extends Node3D

const HumanVisualScript := preload("res://scripts/characters/player_human_visual.gd")
const EXPECTED_CHECKS := 23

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
	_expect(visual.get_node_or_null("EyeWhiteLeft") is MeshInstance3D and visual.get_node_or_null("EyeWhiteRight") is MeshInstance3D, "eye whites are present")
	_expect(visual.get_node_or_null("PupilLeft") is MeshInstance3D and visual.get_node_or_null("PupilRight") is MeshInstance3D, "eye pupils are present")
	_expect(visual.get_node_or_null("EyeGlintLeft") is MeshInstance3D and visual.get_node_or_null("EyeGlintRight") is MeshInstance3D, "eye highlights are present")
	_expect(visual.get_node_or_null("EarLeft") is MeshInstance3D and visual.get_node_or_null("EarRight") is MeshInstance3D, "both ears are present")
	_expect(visual.get_node_or_null("BrowLeft") is MeshInstance3D and visual.get_node_or_null("BrowRight") is MeshInstance3D, "eyebrow details are present")
	_expect(visual.get_node_or_null("Mouth") is MeshInstance3D, "mouth detail is present")
	_expect(visual.get_node_or_null("ShirtCollar") is MeshInstance3D and visual.get_node_or_null("ShirtPocket") is MeshInstance3D, "shirt tailoring details are present")
	_expect(visual.get_node_or_null("ShirtButton0") is MeshInstance3D and visual.get_node_or_null("ShirtButton2") is MeshInstance3D, "shirt buttons are present")
	_expect(visual.get_node_or_null("Belt") is MeshInstance3D and visual.get_node_or_null("BeltBuckle") is MeshInstance3D, "belt and buckle are present")
	_expect(visual.get_node_or_null("LeftLeg/ShoeSole") is MeshInstance3D and visual.get_node_or_null("RightLeg/ShoeLace2") is MeshInstance3D, "shoe sole and laces are present")
	_expect(visual.get_node_or_null("HoodBack") is MeshInstance3D and visual.get_node_or_null("HoodTopSeam") is MeshInstance3D, "hood silhouette and seam are present")
	_expect(visual.get_node_or_null("HoodiePocket") is MeshInstance3D and visual.get_node_or_null("HoodiePocketSeam") is MeshInstance3D, "hoodie front pocket and seam are present")
	_expect(visual.get_node_or_null("HoodieDrawstringLeft") is MeshInstance3D and visual.get_node_or_null("HoodieDrawstringRight") is MeshInstance3D, "hoodie drawstrings are present")
	_expect(visual.get_node_or_null("JeansPocketLeft") is MeshInstance3D and visual.get_node_or_null("JeansPocketRight") is MeshInstance3D, "jeans pocket details are present")
	_expect(visual.get_node_or_null("HairFront") is MeshInstance3D and visual.get_node_or_null("HairCurlLeft") is MeshInstance3D and visual.get_node_or_null("HairCurlRight") is MeshInstance3D, "front hair silhouette details are present")
	print("[player-human] checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("[player-human] FAIL " + failure)
	print("RESULT: " + ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	print("[player-human] %s %s" % ["PASS" if condition else "FAIL", label])
	if not condition:
		failures.append(label)
