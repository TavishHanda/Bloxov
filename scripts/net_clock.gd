class_name NetClock
extends RefCounted
## The raid's moment a player sees online: a guess of the server's clock from the updates it sends, less a short delay so
## there is always a newer update to move everyone toward. On a steady connection that is MIN_DELAY; when updates come
## unevenly it grows (to MAX_DELAY at most), so others keep moving smoothly instead of stopping and jumping. Everyone is
## drawn at view_time() and shots tell the server that same moment, so what you see is what the server checks.
## Used by Network, so it must not reference player or gun scripts.

const MIN_DELAY := 0.1
const MAX_DELAY := 0.25
## How long updates count toward the guess, seconds.
const WINDOW := 4.0
## Lateness that always happens (updates are read once a frame), seconds: adds no delay.
const NORMAL_LATE := 0.02
## The view catches up or falls back this fast (seconds per second), too little to notice; further off than SNAP it jumps.
const CATCH_UP := 0.04
const FALL_BACK := 0.12
const SNAP := 0.5

## How late the slower updates are (1 in 20 is later), seconds.
var lateness := 0.0
var last_arrival := -1.0

var _samples: Array[Vector2] = []   # (arrival on our clock, server's clock less ours)
var _target := 0.0
var _shift := 0.0
var _last_view := -1.0
## The only update so far had been waiting for us (the raid was loading): a rough guess, until one comes in on time.
var _rough := false


func ready() -> bool:
	return not _samples.is_empty()


## An update stamped `server_time` arrived at `arrival` (our clock, seconds). `waited`: our own game stood still and it waited
## for us, so how late it is says nothing about the connection (only used while there is nothing better).
func got(server_time: float, arrival: float, waited := false) -> void:
	if waited and ready() and not _rough:
		last_arrival = arrival
		return
	if _rough:
		_samples.clear()
	_rough = waited
	var first := _samples.is_empty()
	_samples.append(Vector2(arrival, server_time - arrival))
	while _samples[0].x < arrival - WINDOW:
		_samples.pop_front()
	last_arrival = arrival
	# The quickest update is the best guess of the clock; how far behind it the others are is their lateness.
	var gaps: Array[float] = []
	for sample in _samples:
		gaps.append(sample.y)
	gaps.sort()
	var best: float = gaps[-1]
	lateness = best - gaps[int(gaps.size() * 0.05)]
	_target = best - clampf(MIN_DELAY + lateness - NORMAL_LATE, MIN_DELAY, MAX_DELAY)
	if first:
		_shift = _target
		_last_view = arrival


## The server time to draw at (and to tell the server when shooting), at `now` on our clock.
func view_time(now: float) -> float:
	var passed := maxf(now - _last_view, 0.0)
	_last_view = maxf(now, _last_view)
	if absf(_target - _shift) > SNAP:
		_shift = _target
	else:
		_shift = move_toward(_shift, _target, passed * (CATCH_UP if _target > _shift else FALL_BACK))
	return now + _shift
