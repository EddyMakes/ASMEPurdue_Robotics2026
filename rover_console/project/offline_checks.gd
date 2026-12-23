extends RefCounted
# Offline package checks run with --headless -- --smoke-test. No serial port is opened.
var app: Control
var failures: Array[String] = []
var ports_received := false

func observe_usb(event: Dictionary) -> void:
	if event.get("type") == "ports" and event.get("ports") is Array:
		ports_received = true

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	app._input(e)
	app.drive_frame()

func verify(console: Control) -> void:
	app = console
	var tree := app.get_tree()
	print("Starting Rover Console offline checks on ", OS.get_name())
	app.usb.event_received.connect(observe_usb)
	app.refresh_ports()
	for attempt in range(120):
		if app.usb.bridge_available and ports_received:
			break
		await tree.create_timer(.1).timeout
	check(app.usb.bridge_available, "Missing pyserial bridge")
	check(ports_received, "USB helper did not respond to a port scan")
	if ports_received:
		print("USB_SCAN_OK")
	check(app.current_screen == "Connect" and not app.armed, "Unsafe initial state")
	app.on_usb({"type":"ports", "ports":[{"device":"COM14","description":"USB serial device"}]})
	check(app.port_picker.get_item_metadata(0) == "COM14", "Windows port selection")
	app.demo_button.pressed.emit()
	check(app.demo and app.current_screen == "Drive", "Demo did not open Drive")
	if not app.demo:
		app.usb.shutdown()
		tree.quit(1)
		return
	var speed: int = app.speed
	check(app.drive_vector("w") == [speed, speed, speed, speed, speed, speed], "Forward vector")
	check(app.drive_vector("d") == [speed, speed, speed, -speed, -speed, -speed], "Right vector")
	app.drive_arm.pressed.emit()
	check(app.armed,"Demo did not arm")
	key(KEY_W,true)
	check(app.was_driving and app.drive_action == "w","Keyboard failed")
	key(KEY_W,false)
	check(not app.was_driving,"Keyboard release failed")
	key(KEY_RIGHT,true)
	key(KEY_ESCAPE,true)
	check(not app.was_driving and not app.armed,"Esc failed")
	app.toggle_arm()
	app.drive_buttons[3].button_down.emit()
	app.drive_frame()
	check(app.drive_action == "d","Mouse failed")
	app.drive_buttons[3].button_up.emit()
	check(not app.was_driving and app.armed,"Mouse release failed")
	app.motor_checks[0].button_pressed = false
	check(not app.armed and not app.demo_selected[0] and app.selection_mask()==62,"Selection interlock failed")
	app.toggle_arm()
	app.nav["Autonomous"].pressed.emit()
	await tree.process_frame
	await tree.process_frame
	check(not app.armed and not app.playing, "Tab switch failed to disarm")
	var v: SubViewportContainer = app.mission_view
	check(is_instance_valid(v.rover.find_child("Arm",true,false)), "Arm missing")
	check(v.wheels.size()==6,"Wheel count")
	for wheel in v.wheels:
		check(is_instance_valid(wheel) and abs(wheel.position.y - .12)<.001,"Wheel pivot")
	check(app.plan_picker.item_count == 6,"Route count")
	for i in range(app.plan_picker.item_count):
		app.plan_picker.item_selected.emit(i)
		check(not app.playing and app.progress == 0 and app.plan_index == i,"Plan change")
		app.mission_play.pressed.emit()
		await tree.process_frame
		await tree.process_frame
		check(app.playing and app.progress > 0 and not app.armed,"Preview did not start")
		app.mission_play.pressed.emit()
		app.mission_progress_bar.value = .5
		check(is_equal_approx(app.progress,.5) and not app.playing,"Scrubbing failed")
		var dest: float = [-10.0,0.0,2.0,-1.0,10.0,-20.0][i]
		check(is_equal_approx(v.rover.position.z, dest*.5),"Wrong trajectory")
		check(signf(v.wheels[0].rotation.x) == signf(v.wheels[3].rotation.x) or i == 1,"Wheel rotation")
		if i == 1:
			check(v.wheels[0].rotation.x*v.wheels[3].rotation.x<0 and app.mission_heading.text=="090°","Pivot simulation")
		app.toggle_preview()
		app._process(20.0)
		check(is_equal_approx(v.rover.position.z,dest) and not app.playing,"End position")
		check(app.mission_stage.text=="COMPLETE","End state")
		app.reset_preview()
		check(app.mission_progress_bar.value==0 and v.rover.position==Vector3.ZERO,"Reset failed")
		print("Route OK ",app.plan_picker.get_item_text(i))
	for mode in ["Follow","Top","Orbit"]:
		app.camera_buttons[mode].pressed.emit()
		check(v.view_mode==mode and v.camera.global_transform.is_finite(),"Camera mode")
	var start: Vector3 = v.camera.position
	v.rotate_view(Vector2(30,-10))
	check(v.camera.position.distance_to(start) > .01,"Orbit motion")
	v.change_zoom(.8)
	check(is_equal_approx(v.zoom,.8),"Zoom")
	app.toggle_preview()
	app.stop_button.pressed.emit()
	check(not app.playing and not app.armed,"Stop failed")
	app.select_screen("Diagnostics")
	app.log_event("warn","Test warning")
	app.diag_filter.button_pressed = true
	check(app.diag_log.get_parsed_text().contains("Test warning") and not app.diag_log.get_parsed_text().contains("INFO"),"Log filtering")
	app.clear_log()
	check(app.event_count.text == "0","Log clearing")
	app.select_screen("Connect")
	app.toggle_demo()
	await tree.create_timer(.1).timeout
	app.on_usb({"type":"link","state":"ready","message":"Mock ESP32 connection."})
	app.on_usb({"type":"can","state":"running","failed":2,"errors":3,"tec":110,"mask":63})
	check(not app.can_arm() and app.identity_state.text.contains("fault"),"CAN high TEC")
	app.select_screen("Diagnostics")
	check(app.diag_values.tec.text=="110" and app.diag_values.failed.text=="2" and app.diag_note.text.contains("inhibited"),"Diagnostic values")
	app.can_received_at -= 1800
	app.refresh_ui()
	check(app.diag_values.motors.text == "—" and app.identity_state.text.contains("Waiting"),"Stale data")
	app.usb.shutdown()
	if failures.is_empty():
		print("ROVER_V2_VERIFIED")
		print("ROVER_SMOKE_PASS")
	tree.quit(0 if failures.is_empty() else 1)
