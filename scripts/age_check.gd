class_name AgeCheck
extends RefCounted
## The phone apps ask the store for the player's age range (docs/STORE_RULES.md, "Age checks"): Texas, California and Brazil
## want that. Google's library is Play Age Signals, Apple's is Declared Age Range. Only the store knows the age: the game
## gets a range, keeps it in memory until it closes, and never saves, sends or logs it.
##
## Under 13s don't go online: no account, no online raids, no gems. Solo raids work as always. No answer (a computer, a
## country without such a law, "don't share", an error) changes nothing.

enum { UNKNOWN, ASKING, UNDER_13, OLD_ENOUGH, UNVERIFIED }

const LEAST_AGE := 13
const LONGEST_WAIT := 20.0   # seconds; the store's own sheet can be open
const PLAY := "com.google.android.play.agesignals."
# (AgeSignalsStatus in Google's library)
const SHARED := 1
const VERIFICATION_REQUIRED := 3

static var answer: int = UNKNOWN
static var shop_listens := false   # (there's one line to Apple's side: once PhoneStore reads it, it passes the age on)
static var _google: Object
static var _kept: Array = []   # (Java holds the listeners only while a request runs)


## Asks the store, at every start of the app (PhoneApp.start) and again before going online if the age wasn't checked yet.
static func ask() -> void:
	if answer == ASKING:
		return
	if Engine.has_singleton("AndroidRuntime"):
		_ask_google()
	elif OS.has_feature("ios") and ClassDB.class_exists("BloxovStoreKit"):
		_ask_apple()


## Why this player can't go online, or "". Waits for an answer that's on its way.
static func online_block() -> String:
	if answer == UNVERIFIED:
		ask()
	var tree := Engine.get_main_loop() as SceneTree
	var until := Time.get_ticks_msec() + int(LONGEST_WAIT * 1000.0)
	while answer == ASKING and Time.get_ticks_msec() < until:
		await tree.process_frame
	return block_text()


static func block_text() -> String:
	match answer:
		UNDER_13:
			return "Online play is for players 13 and up. You can still play solo raids."
		UNVERIFIED:
			return "The Play Store has to check your age before you can play online. Open the Play Store app, follow its steps, then try again."
	return ""


## `lowest` and `highest`: the ends of the store's range, null where it gave none.
static func from_range(lowest: Variant, highest: Variant) -> int:
	if highest != null and int(highest) < LEAST_AGE:
		return UNDER_13
	if lowest != null:
		return OLD_ENOUGH if int(lowest) >= LEAST_AGE else UNDER_13
	return UNKNOWN


# --- Google Play ---------------------------------------------------------------------------------------------------------

static func _ask_google() -> void:
	var runtime := Engine.get_singleton("AndroidRuntime")
	var test := OS.has_feature("age_test")   # (GitHub's emulator: Google's own stand-in for the store, a player of 10 to 12)
	var factory: Object = JavaClassWrapper.wrap(PLAY + ("testing.FakeAgeSignalsManager" if test else "AgeSignalsManagerFactory"))
	if factory == null:
		return   # (a build without Google's library)
	_google = factory.call("FakeAgeSignalsManager") if test else factory.call("create", runtime.getApplicationContext())
	var requests: Object = JavaClassWrapper.wrap(PLAY + "AgeSignalsAccessRequest")
	if _google == null or requests == null:
		return
	if test:
		_google.setNextAgeSignalsAccessResult(JavaClassWrapper.wrap(PLAY + "AgeSignalsAccessResult").builder().setAgeSignalsStatus(SHARED).build())
		_google.setNextAgeSignalsResult(JavaClassWrapper.wrap(PLAY + "AgeSignalsResult").builder().setAgeLower(10).setAgeUpper(12).build())
	answer = ASKING
	_kept.clear()
	_when_done(_google.requestAgeSignalsAccess(requests.builder().setActivity(runtime.getActivity()).build()), _on_google_access)


## Google answers on Android's own thread: `then` runs on the game's, with the result, or null after an error.
static func _when_done(task: Object, then: Callable) -> void:
	if task == null:
		then.call(null)
		return
	var good: Object = JavaClassWrapper.create_sam_callback("com.google.android.gms.tasks.OnSuccessListener",
		func(result: Object) -> void: then.call_deferred(result))
	var bad: Object = JavaClassWrapper.create_sam_callback("com.google.android.gms.tasks.OnFailureListener",
		func(_error: Object) -> void: then.call_deferred(null))
	_kept.append_array([task, good, bad])
	task.addOnSuccessListener(good)
	task.addOnFailureListener(bad)


static func _on_google_access(result: Object) -> void:
	var status: Variant = result.ageSignalsStatus() if result != null else null
	if status == null or int(status) not in [SHARED, VERIFICATION_REQUIRED]:
		answer = UNKNOWN
	elif int(status) == VERIFICATION_REQUIRED:
		answer = UNVERIFIED
	else:
		var requests: Object = JavaClassWrapper.wrap(PLAY + "AgeSignalsRequest")
		_when_done(_google.checkAgeSignals(requests.builder().build()), _on_google_range)


static func _on_google_range(result: Object) -> void:
	answer = from_range(result.ageLower(), result.ageUpper()) if result != null else UNKNOWN
	if OS.has_feature("age_test"):
		print("AGE CHECK: ", "under 13" if answer == UNDER_13 else "wrong answer %d" % answer)


# --- The App Store (tools/ios_store/Store.swift) -------------------------------------------------------------------------------

static func _ask_apple() -> void:
	answer = ASKING
	var bridge: Object = ClassDB.instantiate("BloxovStoreKit")
	bridge.ask('{"do":"age"}')
	var tree := Engine.get_main_loop() as SceneTree
	while answer == ASKING:
		await tree.process_frame
		if shop_listens:
			continue
		var said: Variant = JSON.parse_string(bridge.answer()) if answer == ASKING else null
		if said is Dictionary and said.get("is") == "age":
			hear_apple(str(said.get("age")))
	bridge.free()


## Apple's side says "13" (13 or older), "0" (younger), or "none": not shared, or no such law where the player lives.
static func hear_apple(age: String) -> void:
	match age:
		"13": answer = OLD_ENOUGH
		"0": answer = UNDER_13
		_: answer = UNKNOWN
