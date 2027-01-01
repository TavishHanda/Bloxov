class_name Look
extends Resource
## A saved lighting look (Look update, 0.19): the sky, ambient light, colour grading and sun of a raid, in one file
## under assets/looks/. Every raid scene (players' games and the server's raid copies) puts `current` on its
## WorldEnvironment and Sun as it's made, so changing the look of the game = pointing `current` at another file.
## `classic.tres` is the look up to 0.18 (the owner asked to keep it, so it can always be put back: point `current`
## at CLASSIC). 0.19.1: `late_afternoon.tres` (the owner picked option C: low warm sun, light haze, less saturated).
## 0.20.10: its tonemap is Filmic (was ACES) with a bit more ambient light, so dark colours indoors aren't crushed to black.
## 0.41.22: the owner picked sunset light for Frontlines and the park and a bluer storm for Riptide (Steam screenshots,
## 2026-12-23): `sunset.tres`, `sunset_park.tres` (the sun from another side), `storm_blue.tres`. The old ones are kept.
## 0.43.12 "Golden" (the owner's pick): those three use the picture's whole brightness (tonemap_exposure and white: nothing got past
## 213 of 255 before), glow, and are lit by their sky (sky_light.gdshaderinc) instead of one flat colour. The rest of it is in the
## buildings' materials (kit_atlas.gdshader). To put the old light back, set ambient_light_source to 2 in the .tres.
## Looks only: nothing here changes what the AI or players can see through.

const CLASSIC := "res://assets/looks/classic.tres"

## The look every raid uses.
static var current := "res://assets/looks/sunset.tres"

@export var title := ""
@export var environment: Environment
## Bright things glow a little (the environment's glow numbers); GameSettings.glow_on leaves it out on Low.
@export var glow := false
@export var sun_transform := Transform3D.IDENTITY
@export var sun_color := Color.WHITE
@export var sun_energy := 1.0
@export var cloud_color := Color(0.97, 0.98, 1.0)
## The thick fog's colour on a map that has it (add_fog).
@export var sight_fog_color := Color(0.74, 0.69, 0.61)


## Puts the look at `path` on `raid`'s WorldEnvironment, Sun and Clouds (whichever it has).
static func apply(raid: Node, path: String = current) -> void:
	var look := load(path) as Look
	if look == null:
		push_error("Look: can't load %s" % path)
		return
	var world := raid.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and look.environment != null:
		world.environment = look.environment
		raid.set_meta(&"look_glow", look.glow)
		GameSettings.glow_on(raid)
	var sun := raid.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		# (only the turn: the sun node's position doesn't matter to a directional light)
		sun.basis = look.sun_transform.basis
		sun.light_color = look.sun_color
		sun.light_energy = look.sun_energy
		GameSettings.shadows_on(sun)
	var clouds := raid.get_node_or_null("Clouds")
	if clouds != null:
		clouds.set("color", look.cloud_color)
	raid.set_meta(&"sight_fog_color", look.sight_fog_color)
	people_seen = INF


## (Fog, owner 2026-12-22: "so you can't just kill ppl from anywhere"; 0.43.0, owner: "too thick and dense", they picked the
## soft haze) Distance haze on `raid`: it builds up from HAZE_FROM metres and is thickest from HAZE_END on, where it still
## leaves outlines, out to the edge of the map. Nobody is drawn past `people` metres (people_seen). Measured from the eye,
## so a scope doesn't cut through, and it's the same on every graphics setting. The raid keeps `people` as its `sight_fog`
## metadata: the AI sees part of that (ai_sight_limit).
const HAZE_FROM := 12.0
const HAZE_END := 105.0
const HAZE_CURVE := 1.5     # (1 even, more = later)
const HAZE_THICK := 0.92    # (1 hides everything; 0.88 up to 0.43.11, when nothing was as bright: this leaves people 90 m off as faint as then)
## How far off people are drawn in the raid being played (PixelModel): the haze leaves outlines, and theirs mustn't show.
static var people_seen := INF


static func add_fog(raid: Node, people: float) -> void:
	raid.set_meta(&"sight_fog", people)
	raid.add_to_group(&"sight_fog")
	people_seen = people
	var clouds := raid.get_node_or_null("Clouds")
	if clouds != null:
		clouds.set("in_fog", false)
	var world := raid.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world == null or world.environment == null:
		return
	var env := world.environment.duplicate() as Environment   # (the saved look itself stays clear)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = HAZE_FROM
	env.fog_depth_end = HAZE_END
	env.fog_depth_curve = HAZE_CURVE
	env.fog_density = HAZE_THICK
	env.fog_light_color = raid.get_meta(&"sight_fog_color", env.fog_light_color)
	# The sky is all haze, unless the look's own sky is painted for it (haze_sky.gdshader: the haze's colour up past the roofs,
	# and the same glow toward the sun).
	var painted := env.sky.sky_material as ShaderMaterial if env.sky != null else null
	env.fog_sky_affect = 0.0 if painted != null else 1.0
	var glow: Variant = painted.get_shader_parameter("scatter") if painted != null else null
	env.fog_sun_scatter = float(glow) if glow != null else 0.0
	world.environment = env


## How far anyone can see people in `node`'s raid, or INF on a map without fog.
static func sight_limit(node: Node) -> float:
	for raid in RaidScope.nodes(node, &"sight_fog"):
		return float(raid.get_meta(&"sight_fog"))
	return INF


## How far the AI sees in the fog, as a share of how far people can (0.41.62, owner: they shouldn't see, shoot or follow you
## through it): 70 m on Frontlines, where someone is about half faded.
const AI_FOG_SIGHT := 0.7


## How far the AI can see in `node`'s raid, INF on a map without fog.
static func ai_sight_limit(node: Node) -> float:
	return sight_limit(node) * AI_FOG_SIGHT


## (0.43.0) Small things nobody can make out from far off stop being drawn sooner on a map with fog, where you now see to the
## far side: loot boxes, doors, bushes and the extracts' masts (metres).
const LOOT_SEEN := 60.0
const DOORS_SEEN := 110.0
const BUSHES_SEEN := 140.0
const EXTRACTS_SEEN := 160.0


static func trim_far(raid: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for box in RaidScope.nodes(raid, &"loot_containers"):
		_end_at(box, LOOT_SEEN)
	for part: Array in [["Doors", DOORS_SEEN], ["KeyDoors", DOORS_SEEN], ["Level/Blocks/Bushes", BUSHES_SEEN], ["Extracts", EXTRACTS_SEEN]]:
		var under := raid.get_node_or_null(NodePath(part[0]))
		if under != null:
			_end_at(under, part[1])


static func _end_at(under: Node, metres: float) -> void:
	for node in [under] + under.find_children("*", "GeometryInstance3D", true, false):
		var piece := node as GeometryInstance3D
		if piece != null and (piece.visibility_range_end <= 0.0 or piece.visibility_range_end > metres):
			piece.visibility_range_end = metres
			piece.visibility_range_end_margin = 0.0


const HIDEOUT_LIGHT := 1.1   # how bright the hideout is with its lights on (HideoutToys fades it)


## What's behind the hideout's walls. Not black (0.41.46): neighbouring faces that are cut up differently leave cracks a
## pixel wide where they meet, and black showed through them as rows of specks on the floor.
const HIDEOUT_BEHIND := Color(0.36, 0.2, 0.12)


## The hideout's light (0.30.8, moved here from HideoutWorld): underground, no sun. ShaderWarm builds the hideout's
## shaders under the same light, so keep the two the same.
static func hideout_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = HIDEOUT_BEHIND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.94, 0.86)   # (0.41.20: the lamps' own colour is baked in now)
	env.ambient_light_energy = HIDEOUT_LIGHT
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env
