extends SceneTree

const CatalogueScript := preload("res://scripts/jobs/job_catalogue.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalogue = CatalogueScript.new()
	var validation: Dictionary = catalogue.validate_catalogue()
	_check(bool(validation.get("ok", false)), "job catalogue has unique IDs and valid metadata")
	_check(int(validation.get("count", 0)) == 3, "initial catalogue contains three scoped career paths")
	_check(catalogue.get_jobs().size() == 3, "full catalogue includes future careers")
	_check(catalogue.get_jobs(false).is_empty(), "unavailable careers are not shown as playable")
	_check(not catalogue.is_available("delivery_worker"), "delivery remains unavailable before its complete loop exists")
	_check(not catalogue.is_available("taxi_driver"), "taxi remains unavailable before pickup and fare systems exist")
	_check(not catalogue.is_available("mechanic_assistant"), "mechanic remains unavailable before repair tasks exist")
	var blocked: Dictionary = catalogue.can_accept("delivery_worker")
	_check(not bool(blocked.get("ok", true)) and String(blocked.get("error", "")) == "job_unavailable",
		"future career cannot be accepted")
	_check(not String(blocked.get("reason_ar", "")).is_empty(), "unavailable career explains its blocker in Arabic")
	var unknown: Dictionary = catalogue.can_accept("not_a_real_job")
	_check(not bool(unknown.get("ok", true)) and String(unknown.get("error", "")) == "unknown_job",
		"unknown job IDs are rejected")
	var copy: Array[Dictionary] = catalogue.get_jobs()
	copy[0]["status"] = CatalogueScript.STATUS_AVAILABLE
	_check(not catalogue.is_available("delivery_worker"), "catalogue results are defensive copies")
	_check(catalogue.get_job("missing").is_empty(), "unknown job lookup returns an empty definition")
	print("[job-catalogue] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[job-catalogue] " + failure)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[job-catalogue] ok   " + label)
	else:
		failures.append(label)
		print("[job-catalogue] FAIL " + label)
