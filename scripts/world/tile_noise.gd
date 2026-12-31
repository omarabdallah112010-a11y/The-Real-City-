class_name TileNoise
extends RefCounted

## Small deterministic hash + value-noise helper.
##
## Deliberately not FastNoiseLite: tile content has to be identical across
## runs and machines so a tile can be rebuilt, tested and cached, and the hash
## here is easy to reason about. It is not a beauty noise, just cheap terrain.


static func hash_int(seed_value: int, x: int, y: int) -> int:
	var h: int = seed_value * 374761393 + x * 668265263 + y * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	return h ^ (h >> 16)


static func hash01(seed_value: int, x: int, y: int) -> float:
	var h := hash_int(seed_value, x, y)
	return float(h & 0xFFFFFF) / float(0xFFFFFF)


static func value_noise(seed_value: int, x: float, y: float) -> float:
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - float(x0)
	var fy := y - float(y0)
	var sx := fx * fx * (3.0 - 2.0 * fx)
	var sy := fy * fy * (3.0 - 2.0 * fy)
	var n00 := hash01(seed_value, x0, y0)
	var n10 := hash01(seed_value, x0 + 1, y0)
	var n01 := hash01(seed_value, x0, y0 + 1)
	var n11 := hash01(seed_value, x0 + 1, y0 + 1)
	var top: float = lerp(n00, n10, sx)
	var bottom: float = lerp(n01, n11, sx)
	return lerp(top, bottom, sy)


static func fbm(seed_value: int, x: float, y: float, octaves: int) -> float:
	var total := 0.0
	var amplitude := 1.0
	var frequency := 1.0
	var norm := 0.0
	for octave in range(octaves):
		total += value_noise(seed_value + octave * 1013, x * frequency, y * frequency) * amplitude
		norm += amplitude
		amplitude *= 0.5
		frequency *= 2.0
	if norm <= 0.0:
		return 0.5
	return total / norm
