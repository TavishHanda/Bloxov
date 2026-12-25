extends RefCounted
## Finds map models drawn from an older gray box than the map has now (the smoke test's "mapmodels" section). The same sum
## as art_source/scripts/built_from.py, which records it whenever a park or Riptide model is drawn: change both together.

const DIR := "res://art_source/buildings/"
const RECORD := "res://art_source/built_from.json"


## The park and Riptide models that need redrawing: names, sorted.
static func stale() -> PackedStringArray:
	var known: Dictionary = _read(RECORD)
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".json"):
			continue
		var data: Variant = _read(DIR + file)
		if not data is Dictionary or not str((data as Dictionary).get("map", "")) in ["park", "riptide"] or not (data as Dictionary).has("boxes"):
			continue
		if known.get(file.get_basename(), "") != fingerprint(data):
			out.append(file.get_basename())
	out.sort()
	return out


static func fingerprint(data: Dictionary) -> String:
	var rows: Array[String] = []
	for b: Dictionary in data["boxes"]:
		rows.append(_row(str(b["kind"]) if b["kind"] else "", b["pos"] + b["size"] + [b["yaw"], b["pitch"]]))
	rows.append(_row("origin", data.get("origin", [0, 0, 0])))
	rows.sort()
	return "\n".join(rows).sha256_text().left(16)


static func _row(kind: String, values: Array) -> String:
	var parts := PackedStringArray([kind])
	for v: float in values:
		parts.append(str(roundi(v * 1000.0)))
	return ",".join(parts)


static func _read(path: String) -> Variant:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return {} if parsed == null else parsed
