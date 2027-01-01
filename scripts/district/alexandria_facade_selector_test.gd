extends SceneTree

const Selector := preload("res://scripts/district/alexandria_facade_selector.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_check(Selector.choose({"building": "villa", "building:levels": "2"}, "Agami") == Selector.COASTAL_VILLA, "coastal villa")
	_check(Selector.choose({"building": "apartments", "building:levels": "6"}, "Smouha") == Selector.MODERN_APARTMENT, "contemporary apartment")
	_check(Selector.choose({"building": "residential", "building:levels": "4"}, "Sidi Bishr") == Selector.EVERYDAY_WALKUP, "everyday walk-up")
	_check(Selector.choose({"building": "residential", "building:levels": "4", "shop": "bakery"}, "Attarin") == Selector.HERITAGE, "historic mixed-use context")
	_check(Selector.choose({"building": "commercial", "shop": "yes"}, "Sidi Bishr", true) == Selector.CORNER_MIXED_USE, "corner commercial frontage")
	_check(Selector.choose({"building": "commercial", "shop": "yes", "building:levels": "7"}, "Sidi Bishr") == Selector.MIXED_USE_MIDRISE, "mixed-use mid-rise")
	_check(Selector.choose({"building": "residential", "building:levels": "6"}, "Sidi Bishr", false, 3) == Selector.MODERN_APARTMENT, "stable residential variation")
	_check(Selector.choose({"building": "residential", "building:levels": "6"}, "Sidi Bishr", false, 3) == Selector.choose({"building": "residential", "building:levels": "6"}, "Sidi Bishr", false, 3), "deterministic repeat")
	_check(Selector.choose({"building": "villa", "building:levels": "2"}, "Smouha") != Selector.COASTAL_VILLA, "villa not misclassified outside coastal context")
	print("[facade-selector] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[facade-selector] PASS %s" % label)
	else:
		failures += 1
		push_error("[facade-selector] FAIL %s" % label)
