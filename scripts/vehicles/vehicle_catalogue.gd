class_name VehicleCatalogue
extends RefCounted

## Canonical fictional in-game vehicle catalogue.
## Prices are balancing placeholders, not real-world market prices.
## This data-only module deliberately does not debit money, save ownership,
## or spawn vehicles: those operations must use the project's authoritative
## economy/save/vehicle services once their APIs exist.

const VEHICLES: Array[Dictionary] = [
	{"id": "bike_city_01", "class": "bicycle", "name_ar": "دراجة مدينة", "name_en": "City Bicycle", "price": 3200, "max_speed_kmh": 25.0, "acceleration": 3.0, "braking": 5.0, "handling": 7.0, "seats": 1, "storage_l": 8, "energy": "human", "shop_category": "bicycles"},
	{"id": "bike_mountain_01", "class": "bicycle", "name_ar": "دراجة جبلية", "name_en": "Trail Bicycle", "price": 4800, "max_speed_kmh": 30.0, "acceleration": 3.5, "braking": 6.0, "handling": 8.0, "seats": 1, "storage_l": 5, "energy": "human", "shop_category": "bicycles"},
	{"id": "moto_scooter_01", "class": "motorcycle", "name_ar": "سكوتر المدينة", "name_en": "City Scooter", "price": 28500, "max_speed_kmh": 85.0, "acceleration": 5.0, "braking": 5.0, "handling": 6.0, "seats": 2, "storage_l": 18, "energy": "fuel", "shop_category": "motorcycles"},
	{"id": "moto_commuter_01", "class": "motorcycle", "name_ar": "دراجة نارية عملية", "name_en": "Commuter Motorcycle", "price": 42000, "max_speed_kmh": 110.0, "acceleration": 6.0, "braking": 6.0, "handling": 7.0, "seats": 2, "storage_l": 10, "energy": "fuel", "shop_category": "motorcycles"},
	{"id": "car_compact_01", "class": "car", "name_ar": "سيارة اقتصادية", "name_en": "Compact Car", "price": 185000, "max_speed_kmh": 155.0, "acceleration": 5.0, "braking": 6.0, "handling": 6.0, "seats": 5, "storage_l": 280, "energy": "fuel", "shop_category": "cars"},
	{"id": "car_sedan_01", "class": "car", "name_ar": "سيدان عائلية", "name_en": "Family Sedan", "price": 265000, "max_speed_kmh": 175.0, "acceleration": 6.0, "braking": 7.0, "handling": 7.0, "seats": 5, "storage_l": 420, "energy": "fuel", "shop_category": "cars"},
	{"id": "car_suv_01", "class": "car", "name_ar": "سيارة متعددة الاستخدام", "name_en": "Utility SUV", "price": 390000, "max_speed_kmh": 165.0, "acceleration": 5.0, "braking": 6.0, "handling": 5.0, "seats": 5, "storage_l": 520, "energy": "fuel", "shop_category": "cars"},
	{"id": "car_pickup_01", "class": "car", "name_ar": "بيك أب خدمات", "name_en": "Utility Pickup", "price": 310000, "max_speed_kmh": 150.0, "acceleration": 4.5, "braking": 6.0, "handling": 5.0, "seats": 2, "storage_l": 900, "energy": "fuel", "shop_category": "cars"}
]

static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for vehicle in VEHICLES:
		result.append(vehicle.duplicate(true))
	return result

static func get_vehicle(vehicle_id: String) -> Dictionary:
	for vehicle in VEHICLES:
		if String(vehicle.get("id", "")) == vehicle_id:
			return vehicle.duplicate(true)
	return {}

static func by_class(vehicle_class: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for vehicle in VEHICLES:
		if String(vehicle.get("class", "")) == vehicle_class:
			result.append(vehicle.duplicate(true))
	return result

static func by_shop_category(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for vehicle in VEHICLES:
		if String(vehicle.get("shop_category", "")) == category:
			result.append(vehicle.duplicate(true))
	return result

static func validate_catalogue() -> Array[String]:
	var errors: Array[String] = []
	var seen_ids: Dictionary = {}
	for vehicle in VEHICLES:
		var vehicle_id := String(vehicle.get("id", ""))
		if vehicle_id.is_empty():
			errors.append("Vehicle has an empty stable ID")
		elif seen_ids.has(vehicle_id):
			errors.append("Duplicate vehicle ID: %s" % vehicle_id)
		else:
			seen_ids[vehicle_id] = true
		if int(vehicle.get("price", 0)) <= 0:
			errors.append("Vehicle %s has a non-positive price" % vehicle_id)
		if not ["bicycle", "motorcycle", "car"].has(String(vehicle.get("class", ""))):
			errors.append("Vehicle %s has an unsupported class" % vehicle_id)
		if float(vehicle.get("max_speed_kmh", 0.0)) <= 0.0:
			errors.append("Vehicle %s has an invalid maximum speed" % vehicle_id)
		if int(vehicle.get("seats", 0)) < 1:
			errors.append("Vehicle %s has an invalid seat count" % vehicle_id)
	return errors
