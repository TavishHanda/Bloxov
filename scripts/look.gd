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
## Looks only: nothing here changes what the AI or players can see through.

const CLASSIC := "res://assets/looks/classic.tres"

## The look every raid uses.
static var current := "res://assets/looks/sunset.tres"

@export var title := ""
@export var environment: Environment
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


## (Fog, owner 2026-12-22: "so you can't just kill ppl from anywhere") Thick distance fog on `raid`: clear up close,
## thickening from FOG_FROM of `end`, and solid at `end` metres, sky included (so nothing stands out against it).
## Measured from the eye, so a scope doesn't cut through, and it's the same on every graphics setting. The raid keeps
## `end` as its `sight_fog` metadata: the AI sees part of that (ai_sight_limit).
const FOG_FROM := 0.35


static func add_fog(raid: Node, end: float) -> void:
	raid.set_meta(&"sight_fog", end)
	raid.add_to_group(&"sight_fog")
	var world := raid.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world == null or world.environment == null:
		return
	var env := world.environment.duplicate() as Environment   # (the saved look itself stays clear)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = end * FOG_FROM
	env.fog_depth_end = end
	env.fog_depth_curve = 1.0
	env.fog_density = 1.0
	env.fog_light_color = raid.get_meta(&"sight_fog_color", env.fog_light_color)
	env.fog_sun_scatter = 0.0
	# The sky is all fog, unless the look's own sky is painted for it (haze_sky.gdshader: the fog's colour up past the roofs).
	env.fog_sky_affect = 0.0 if env.sky != null and env.sky.sky_material is ShaderMaterial else 1.0
	world.environment = env


## How far anyone can see in `node`'s raid: the fog's end, or INF on a map without fog.
static func sight_limit(node: Node) -> float:
	for raid in RaidScope.nodes(node, &"sight_fog"):
		return float(raid.get_meta(&"sight_fog"))
	return INF


## How far the AI sees in the fog, as a share of its end (0.41.62, owner: they shouldn't see, shoot or follow you through
## it). Someone fades out well before the fog is solid: at 0.7 you can still just make them out, by 0.85 they're gone.
const AI_FOG_SIGHT := 0.7


## How far the AI can see in `node`'s raid, INF on a map without fog.
static func ai_sight_limit(node: Node) -> float:
	return sight_limit(node) * AI_FOG_SIGHT


## Stops `camera` drawing what the fog hides anyway (fewer things to draw). `spare`: a little past the fog's end.
static func limit_camera(camera: Camera3D, spare := 5.0) -> void:
	var limit := sight_limit(camera)
	if limit < INF:
		camera.far = limit + spare


## The map's standing pieces behind the fog aren't drawn at all. The camera's own limit is a flat plane, so past it to the
## sides, and in any big piece that only pokes through it, there was still plenty to draw that nobody could see (0.41.15).
## Each piece goes once all of it is behind the fog: the engine measures to its middle, so half its size is added.
static func hide_behind_fog(raid: Node, level: Node) -> void:
	if DisplayServer.get_name() == "headless" or not raid.has_meta(&"sight_fog"):
		return
	for node in level.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null:
			continue
		var reach := fog_reach(float(raid.get_meta(&"sight_fog")), piece)
		if piece.visibility_range_end <= 0.0 or piece.visibility_range_end > reach:
			piece.visibility_range_end = reach
			piece.visibility_range_end_margin = 0.0


## How far from its middle `piece` can still show through fog that is solid at `end` metres (and a metre to spare).
static func fog_reach(end: float, piece: MeshInstance3D) -> float:
	return end + 1.0 + (piece.global_transform * piece.get_aabb()).size.length() * 0.5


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
