@tool
extends EditorPlugin
## Puts Google's Play Age Signals library in the Android app. tools/build_phone.sh copies this folder into addons/ for a Gradle
## build; scripts/age_check.gd calls the library. Notes: https://developer.android.com/google/play/age-signals/release-notes

var _export := AgeExport.new()


func _enter_tree() -> void:
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class AgeExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "BloxovAge"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return ["com.google.android.play:age-signals:0.0.6"]
