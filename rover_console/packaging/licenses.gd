extends SceneTree
func _initialize() -> void:
	var entries := PackedStringArray(["Godot Engine", "", Engine.get_license_text()])
	var included: Dictionary = Engine.get_license_info()
	var names := included.keys()
	names.sort()
	for key in names:
		entries.append("\n" + String(key) + "\n" + String(included[key]))
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string("\n".join(entries))
	output.close()
	quit()
