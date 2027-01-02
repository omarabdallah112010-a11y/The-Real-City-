extends SceneTree

const Sign := preload("res://scripts/district/alexandria_verified_shop_sign.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	var sign := Sign.new()
	_check(not sign.configure({"evidence": "needs_review", "source_id": "node/1", "name:ar": "اسم غير مؤكد"}), "reject unverified POI")
	_check(sign.get_child_count() == 0, "unverified POI creates no sign")
	_check(not sign.configure({"evidence": "verified_osm", "name:ar": "اسم بلا معرّف"}), "reject missing provenance id")
	_check(sign.configure({"evidence": "verified_osm", "source_id": "node/123", "name:ar": "مكتبة الإسكندرية"}), "accept verified Arabic name")
	_check(sign.get_displayed_name() == "مكتبة الإسكندرية", "prefer supplied Arabic name")
	_check(sign.get_poi_id() == "node/123", "retain source POI id")
	_check(sign.get_child_count() == 2, "create board and label")
	_check(sign.configure({"evidence": "verified_secondary", "source_id": "way/456", "name:en": "Example Store"}), "accept verified secondary English name")
	_check(sign.get_displayed_name() == "Example Store", "use supplied English fallback")
	_check(not sign.configure({"evidence": "generic_filler", "source_id": "way/789", "name": "Invented Shop"}), "reject generic filler name")
	print("[verified-shop-sign] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[verified-shop-sign] PASS %s" % label)
	else:
		failures += 1
		push_error("[verified-shop-sign] FAIL %s" % label)
