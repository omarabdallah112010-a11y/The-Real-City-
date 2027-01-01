class_name AlexandriaFacadeSelector
extends RefCounted

## Deterministic art-direction layer for choosing one of the authored Alexandria
## facade families. It deliberately does not instantiate scenes or change OSM
## footprints, dimensions, coordinates, collision, or streaming ownership.
## Integration belongs at the district builder's per-building emission seam.

const HERITAGE := "heritage_mixed_use"
const COASTAL_VILLA := "coastal_villa"
const MODERN_APARTMENT := "modern_apartment"
const EVERYDAY_WALKUP := "everyday_walkup"
const CORNER_MIXED_USE := "corner_mixed_use"
const MIXED_USE_MIDRISE := "mixed_use_midrise"

const HISTORIC_AREAS := ["mansheya", "attarin", "anfushi", "anfooshi", "bahary", "ras el tin", "kom el deka", "manshiyya", "al manshiyah"]
const CONTEMPORARY_AREAS := ["smouha", "rushdy", "kafr abdo", "saba pasha"]
const COASTAL_AREAS := ["agami", "bitash", "hanoville", "el agamy"]

## area_context is a supplied neighbourhood label; is_corner must come from
## road-frontage analysis. Neither is guessed from a random seed.
static func choose(tags: Dictionary, area_context: String = "", is_corner: bool = false, stable_id: int = 0) -> String:
	var building := String(tags.get("building", "")).to_lower()
	var levels := int(String(tags.get("building:levels", "0")))
	var use := String(tags.get("building:use", tags.get("landuse", ""))).to_lower()
	var name := area_context.to_lower().replace("_", " ").strip_edges()
	var historic := _contains_any(name, HISTORIC_AREAS)
	var contemporary := _contains_any(name, CONTEMPORARY_AREAS)
	var coastal := _contains_any(name, COASTAL_AREAS)
	var shop := tags.has("shop") or use == "retail" or building == "retail"
	var villa := building == "villa" or building == "bungalow" or use == "villa"
	var residential := building == "residential" or building == "apartments" or building == "house" or building == "detached" or villa

	# Historic context alone is insufficient: require an explicit heritage cue or
	# a low-rise mixed-use/residential building in a known historic area.
	if historic and (tags.has("historic") or tags.has("heritage") or (levels > 0 and levels <= 4 and (shop or residential))):
		return HERITAGE
	if villa and coastal:
		return COASTAL_VILLA
	if is_corner and shop and (residential or building == "commercial" or building == "retail"):
		return CORNER_MIXED_USE
	if contemporary and residential and levels >= 5:
		return MODERN_APARTMENT
	if shop and residential:
		return MIXED_USE_MIDRISE if levels >= 5 else EVERYDAY_WALKUP
	if residential:
		if levels >= 6 and posmod(stable_id, 3) == 0:
			return MODERN_APARTMENT
		return EVERYDAY_WALKUP
	if shop or building == "commercial":
		return MIXED_USE_MIDRISE if levels >= 5 else EVERYDAY_WALKUP
	return EVERYDAY_WALKUP

static func _contains_any(value: String, candidates: Array) -> bool:
	for candidate in candidates:
		if value.contains(String(candidate)):
			return true
	return false
