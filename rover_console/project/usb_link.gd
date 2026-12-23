extends Node

signal event_received(event: Dictionary)
const SCRIPT_PATH := "res://usb_bridge.py"
var process_id := -1
var stdio: FileAccess
var stderr: FileAccess
var buffer := PackedByteArray()
var bridge_available := false


func start() -> void:
	if stdio != null:
		return
	var folder := OS.get_executable_path().get_base_dir()
	var executable := folder.path_join("RoverUSB")
	var args := PackedStringArray()
	if OS.has_feature("windows"):
		var script := folder.path_join("usb/usb_bridge.py")
		executable = folder.path_join("usb/python.exe")
		if OS.has_feature("editor"):
			script = ProjectSettings.globalize_path(SCRIPT_PATH)
			executable = OS.get_environment("ROVER_PYTHON")
			if executable.is_empty():
				executable = "python.exe"
		elif not FileAccess.file_exists(executable) or not FileAccess.file_exists(script):
			report("USB support files missing. Extract the entire Windows ZIP before opening Rover Console.")
			return
		args.append_array(PackedStringArray(["-B", "-u", script]))
	elif not FileAccess.file_exists(executable):
		executable = OS.get_environment("ROVER_PYTHON")
		if executable.is_empty():
			executable = "/usr/bin/env"
			args.append("python3")
		var source := FileAccess.get_file_as_string(SCRIPT_PATH)
		if source.is_empty():
			report("USB bridge program is missing.")
			return
		args.append_array(PackedStringArray(["-u", "-c", source]))
	var process := OS.execute_with_pipe(executable, args, false)
	if process.is_empty():
		if OS.has_feature("editor"):
			report("Could not start Python. Set ROVER_PYTHON to a Python with pyserial.")
		else:
			report("Could not start USB support. Check that the complete app was extracted.")
		return
	process_id = process["pid"]
	stdio = process["stdio"]
	stderr = process["stderr"]


func report(message: String) -> void:
	event_received.emit({ "type": "link", "state": "offline", "message": message })


func send(event: Dictionary) -> bool:
	if stdio == null:
		return false
	return stdio.store_buffer((JSON.stringify(event) + "\n").to_utf8_buffer())


func _process(_delta: float) -> void:
	if stdio == null:
		return
	buffer.append_array(stdio.get_buffer(8192))
	var end := buffer.find(10)
	while end >= 0:
		var data: Variant = JSON.parse_string(buffer.slice(0, end).get_string_from_utf8())
		buffer = buffer.slice(end + 1)
		if data is Dictionary:
			if data.get("type") == "bridge":
				bridge_available = data.get("available", false)
			event_received.emit(data)
		end = buffer.find(10)
	if buffer.size() > 8192:
		buffer.clear()
	var errors := stderr.get_buffer(2048).get_string_from_utf8().strip_edges()
	if not errors.is_empty():
		event_received.emit({ "type": "log", "level": "warn", "message": errors.left(240) })
	if not OS.is_process_running(process_id):
		stdio = null
		stderr = null
		buffer.clear()
		bridge_available = false
		report("USB bridge exited. Refresh ports to try again.")


func shutdown() -> void:
	send({ "type": "stop" })
	send({ "type": "quit" })
