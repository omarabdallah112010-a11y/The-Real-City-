extends SceneTree

const Catalogue := preload("res://scripts/vehicles/vehicle_catalogue.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_check(Catalogue.validate_catalogue().is_empty(), "catalogue validation")
	_check(Catalogue.all().size() == 8, "eight initial vehicle entries")
	_check(Catalogue.by_class("bicycle").size() == 2, "two bicycle variants")
	_check(Catalogue.by_class("motorcycle").size() == 2, "two motorcycle variants")
	_check(Catalogue.by_class("car").size() == 4, "four car variants")
	_check(Catalogue.by_shop_category("cars").size() == 4, "car showroom filter")
	_check(Catalogue.get_vehicle("car_sedan_01").get("seats", 0) == 5, "sedan passenger capacity")
	_check(Catalogue.get_vehicle("bike_city_01").get("energy", "") == "human", "bicycle energy type")
	_check(Catalogue.get_vehicle("unknown_vehicle").is_empty(), "unknown vehicle safely returns empty")
	var copy := Catalogue.get_vehicle("car_compact_01")
	copy["price"] = 1
	_check(int(Catalogue.get_vehicle("car_compact_01").get("price", 0)) == 185000, "returned records cannot mutate canonical data")
	print("[vehicle-catalogue] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[vehicle-catalogue] PASS %s" % label)
	else:
		failures += 1
		push_error("[vehicle-catalogue] FAIL %s" % label)
