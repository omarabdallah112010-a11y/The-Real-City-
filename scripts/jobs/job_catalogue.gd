extends RefCounted
class_name JobCatalogue

## Data-only career catalogue. A job stays unavailable until its complete
## workplace, interaction loop, payout and save/reload path are implemented.
const STATUS_AVAILABLE := "available"
const STATUS_COMING_SOON := "coming_soon"

const _JOBS: Array[Dictionary] = [
	{
		"id": "delivery_worker",
		"title_ar": "عامل توصيل",
		"category": "delivery",
		"workplace_type": "dispatch_point",
		"status": STATUS_COMING_SOON,
		"unavailable_reason_ar": "نظام استلام الطلبات والتوصيل وحفظ العقود لم يكتمل بعد.",
		"required_systems": ["verified_dispatch_poi", "delivery_objective_loop", "exactly_once_payout", "career_save"]
	},
	{
		"id": "taxi_driver",
		"title_ar": "سائق أجرة",
		"category": "transport",
		"workplace_type": "taxi_stand",
		"status": STATUS_COMING_SOON,
		"unavailable_reason_ar": "نظام استقبال الركاب والاستلام والتوصيل وحساب الأجرة لم يكتمل بعد.",
		"required_systems": ["verified_taxi_stand", "passenger_pickup_dropoff", "fare_settlement", "career_save"]
	},
	{
		"id": "mechanic_assistant",
		"title_ar": "مساعد ميكانيكي",
		"category": "workshop",
		"workplace_type": "workshop",
		"status": STATUS_COMING_SOON,
		"unavailable_reason_ar": "نظام تذاكر الصيانة وخطوات الإصلاح وحفظ المكافآت لم يكتمل بعد.",
		"required_systems": ["verified_workshop_poi", "repair_ticket_loop", "exactly_once_payout", "career_save"]
	}
]


func get_jobs(include_unavailable: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for definition in _JOBS:
		if include_unavailable or String(definition.get("status", "")) == STATUS_AVAILABLE:
			result.append(definition.duplicate(true))
	return result


func get_job(job_id: String) -> Dictionary:
	for definition in _JOBS:
		if String(definition.get("id", "")) == job_id:
			return definition.duplicate(true)
	return {}


func is_available(job_id: String) -> bool:
	var definition := get_job(job_id)
	return not definition.is_empty() and String(definition.get("status", "")) == STATUS_AVAILABLE


func can_accept(job_id: String) -> Dictionary:
	var definition := get_job(job_id)
	if definition.is_empty():
		return {"ok": false, "error": "unknown_job"}
	if String(definition.get("status", "")) != STATUS_AVAILABLE:
		return {
			"ok": false,
			"error": "job_unavailable",
			"reason_ar": String(definition.get("unavailable_reason_ar", "الوظيفة غير متاحة حاليًا."))
		}
	return {"ok": true, "job": definition}


func validate_catalogue() -> Dictionary:
	var seen: Dictionary = {}
	for definition in _JOBS:
		var job_id := String(definition.get("id", ""))
		if job_id.is_empty() or seen.has(job_id):
			return {"ok": false, "error": "invalid_or_duplicate_id", "job_id": job_id}
		seen[job_id] = true
		if String(definition.get("title_ar", "")).is_empty():
			return {"ok": false, "error": "missing_arabic_title", "job_id": job_id}
		if not [STATUS_AVAILABLE, STATUS_COMING_SOON].has(String(definition.get("status", ""))):
			return {"ok": false, "error": "invalid_status", "job_id": job_id}
		if String(definition.get("status", "")) == STATUS_COMING_SOON \
			and String(definition.get("unavailable_reason_ar", "")).is_empty():
			return {"ok": false, "error": "missing_unavailable_reason", "job_id": job_id}
	return {"ok": true, "count": _JOBS.size()}
