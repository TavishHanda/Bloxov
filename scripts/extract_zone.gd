class_name ExtractZone
extends Area3D
## Stand inside an open extract for `extract_time` seconds to leave the raid with your loot.
## The Raid decides which extracts are open each raid.

signal extracted(zone: ExtractZone)

@export var extract_name := "Extract"
@export var extract_time := 7.0
## Set: closed until the MapSwitch with this switch_id is thrown (Riptide's sub bay), never one of the random open ones.
@export var needs_power := ""
## Room over it (m) where there is a roof: the mast is made that much smaller (hitbox sweep, 2026-12-23: the staff
## tunnel's stood up out of the paving above it). 0 = open sky.
@export var headroom := 0.0
const MAST_TOP := 5.95

## The dashed square painted round the zone, the mast's lamp (green open, red closed) and the beam from it.
@onready var pad: Node3D = $Pad
@onready var lamp: MeshInstance3D = $Mast/Lamp
@onready var beam: Node3D = $Beam

var is_open := true
## Seconds the player has been standing in it.
var progress := 0.0
var player_inside: Player = null

## Shared by every closed pad (built once, on first use).
static var _closed_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("extracts")
	if headroom > 0.0:
		($Mast as Node3D).scale = Vector3.ONE * minf(headroom / MAST_TOP, 1.0)
	if DisplayServer.get_name() != "headless":
		_join(pad)
		_join($Mast, [lamp])
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func set_open(open: bool) -> void:
	is_open = open
	beam.visible = open
	var closed: Material = null if open else _closed_pad_material()
	for dash: MeshInstance3D in pad.get_children():
		dash.material_override = closed
	lamp.material_override = closed


## (0.41.35) Joins the meshes under `parent` (not `apart`) into one: a zone's dashes and mast were 23 draw calls, and
## you see several zones at once from across the map.
func _join(parent: Node3D, apart: Array[MeshInstance3D] = []) -> void:
	var tools := {}   # material -> SurfaceTool
	var first: MeshInstance3D = null
	for piece: MeshInstance3D in parent.find_children("*", "MeshInstance3D", false, false):
		if piece in apart or not piece.visible:
			continue
		first = piece if first == null else first
		for i in piece.mesh.get_surface_count():
			var tool: SurfaceTool = tools.get_or_add(piece.get_active_material(i), SurfaceTool.new())
			tool.append_from(piece.mesh, i, piece.transform)
		parent.remove_child(piece)
		piece.queue_free()
	if first == null:
		return
	var mesh: ArrayMesh = null
	for material: Material in tools:
		mesh = (tools[material] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	var joined := MeshInstance3D.new()
	joined.name = "Joined"
	joined.mesh = mesh
	joined.cast_shadow = first.cast_shadow
	parent.add_child(joined)


static func _closed_pad_material() -> StandardMaterial3D:
	if _closed_material == null:
		_closed_material = StandardMaterial3D.new()
		_closed_material.albedo_color = Color(0.55, 0.13, 0.1)
	return _closed_material


func _physics_process(delta: float) -> void:
	if is_open and player_inside != null and not player_inside.out_of_fight():
		progress += delta
		if progress >= extract_time:
			progress = 0.0
			extracted.emit(self)
	else:
		progress = 0.0


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		player_inside = body


func _on_body_exited(body: Node3D) -> void:
	if body == player_inside:
		player_inside = null
