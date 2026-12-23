extends Control

const RoverView := preload("res://rover_view.gd")
const UsbLink := preload("res://usb_link.gd")
const Symbols := preload("res://symbols.gd")
const Studio := preload("res://studio.gd")
const BG := Color("#101114")
const RAIL := Color("#151619")
const PANEL := Color("#191b1f")
const INSET := Color("#101114")
const OUTLINE := Color("#32343a")
const LIGHT := Color("#f5f5f4")
const MUTED := Color("#b4b6bc")
const DIM := Color("#92969f")
const MINT := Color("#7bdeb1")
const GOLD := Color("#f1c982")
const AMBER := Color("#f5be6a")
const RED := Color("#ff8781")
const CLEAR := Color.TRANSPARENT
const BLUE := Color("#83c6ff")
var heading_font: SystemFont
var clock_label: Label
var foot_link: Label
var foot_can: Label
var foot_count: Label
var next_status := 0
var checked_count: Label
var map_note: Label
var camera_buttons: Dictionary
var route_time: Label
var duration_label: Label
var route_icon: TextureRect
var diag_filter: CheckBox
var event_count: Label
var ui_refresh: Button
var connect_more: Button
var button_gap: Control
var play_icon: TextureRect
var connect_icon: TextureRect
var demo_icon: TextureRect
var disconnect_icon: TextureRect
var diag_icon: TextureRect
const SCREENS := ["Connect", "Drive", "Autonomous", "Diagnostics"]
const DEFAULT_PORT_MESSAGE := "Connect a USB data cable, then refresh the port list."
const PROFILE_PATH := "user://drive_profile.cfg"

var display_font: SystemFont
var mono_font: SystemFont
var body_slot: Control
var nav: Dictionary
var identity_state: Label
var stop_button: Button
var current_screen := ""
var current_page: Control
var usb: Node
var demo := false
var ports: Array = []
var current_port := ""
var p_state := "offline"
var p_message := DEFAULT_PORT_MESSAGE
var can: Dictionary = {}
var can_received_at := -5000
var log_entries: Array[Dictionary] = []
var last_fault := ""
var last_can_warning_at := -5000
var port_picker: OptionButton
var port_hint: Label
var connect_button: Button
var disconnect_button: Button
var demo_button: Button

var armed := false
var selected: Array[bool] = [false, false, false, false, false, false]
var demo_selected: Array[bool] = [true, true, true, true, true, true]
var demo_sides: Array[int] = [1, 1, 1, 2, 2, 2]
var demo_inverted: Array[bool] = [false, false, false, false, false, false]
var sides: Array[int] = [0, 0, 0, 0, 0, 0]
var inverted: Array[bool] = [false, false, false, false, false, false]
var speed := 10
var keys: Dictionary = {}
var held := ""
var next_send := 0
var was_driving := false
var drive_action := ""
var drive_arm: Button
var drive_label: Label
var motor_checks: Array[CheckButton] = []
var motor_links: Array[Label] = []
var output_values: Array[Label] = []
var drive_buttons: Array[Button] = []
var speed_label: Label
var diag_values: Dictionary
var diag_log: RichTextLabel
var diag_note: Label

var mission_view: SubViewportContainer
var mission_title: Label
var mission_detail: Label
var mission_metric: Label
var mission_heading: Label
var mission_stage: Label
var mission_progress_bar: HSlider
var mission_play: Button
var plan_picker: OptionButton
var plan_index := 0
var progress := 0.0
var playing := false
# Add a route here to put it in the Autonomous menu. Times are in seconds.
var plan_requests := [
	{ "name": "Drive 10 m forward", "kind": "forward", "distance": 10.0, "time": 8.0 },
	{ "name": "Rotate 180°", "kind": "turn", "distance": 0.0, "time": 3.5 },
	{ "name": "Drive 2 m backward", "kind": "reverse", "distance": 2.0, "time": 4.0 },
	{ "name": "Drive 1 m forward", "kind": "forward", "distance": 1.0, "time": 2.5 },
	{ "name": "Drive 10 m backward", "kind": "reverse", "distance": 10.0, "time": 8.0 },
	{ "name": "Drive 20 m forward", "kind": "forward", "distance": 20.0, "time": 16.0 }
]


func _ready() -> void:
	get_tree().auto_accept_quit = false
	configure_window()
	build_theme()
	build_shell()
	load_profile()
	log_event("info", "Rover Console started.")
	usb = UsbLink.new()
	add_child(usb)
	usb.event_received.connect(on_usb)
	usb.start()
	var args := OS.get_cmdline_user_args()
	demo = "--demo" in args
	var initial := "Drive" if demo else "Connect"
	for value in SCREENS:
		if ("--screen=" + value.to_lower()) in args:
			initial = value
	select_screen(initial)
	if "--smoke-test" in args:
		call_deferred("run_smoke_test")


func configure_window() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	var win := get_window()
	DisplayServer.window_set_title("Rover Console")
	if win.mode != Window.MODE_WINDOWED or win.size != Vector2i(1248,760):
		return
	# Leave room for the title bar and taskbar on smaller laptop displays.
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	var factor := minf(DisplayServer.screen_get_scale(win.current_screen),
			minf(area.size.x * .93 / 1248.0,area.size.y * .90 / 760.0))
	if OS.has_feature("windows") and factor > 0.0 and factor < 1.0:
		var fitted := Vector2i(Vector2(1248,760) * factor)
		win.min_size = win.min_size.min(fitted)
		win.size = fitted
		win.position = area.position + (area.size - win.size) / 2
	elif factor > 1.1:
		win.size = Vector2i(Vector2(1248,760) * factor)
		win.position = area.position + (area.size - win.size) / 2


func build_theme() -> void:
	display_font = SystemFont.new()
	display_font.font_names = PackedStringArray(["Helvetica Neue", "Inter", "Segoe UI", "Arial"])
	display_font.font_weight = 500
	heading_font = SystemFont.new()
	heading_font.font_names = PackedStringArray(["Avenir Next", "Segoe UI", "Arial"])
	heading_font.font_weight = 700
	mono_font = SystemFont.new()
	mono_font.font_names = PackedStringArray(["Menlo", "Consolas", "Monospace"])
	var ui := Theme.new()
	ui.default_font = display_font
	ui.default_font_size = 15
	ui.set_color("font_color", "Label", LIGHT)
	for kind in ["Button", "OptionButton"]:
		ui.set_stylebox("normal",kind,skin(INSET if kind=="OptionButton" else Color("#24262b"), Color("#3a3c42"),8,14,7))
		ui.set_stylebox("hover",kind,skin(Color("#303239"),Color("#5b5e65"),8,14,7))
		ui.set_stylebox("pressed",kind,skin(Color("#433825"),GOLD,8,14,7))
		ui.set_stylebox("disabled",kind,skin(INSET,OUTLINE,8,14,7))
		ui.set_stylebox("focus",kind,skin(CLEAR,Color(GOLD,.7),8,0,0))
		ui.set_constant("h_separation",kind,8)
		for prop in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			ui.set_color(prop,kind,LIGHT)
		ui.set_color("font_disabled_color",kind,DIM)
	ui.set_icon("arrow","OptionButton",Symbols.get_icon("chevron",16))
	ui.set_constant("arrow_margin","OptionButton",12)
	ui.set_constant("h_separation","OptionButton",12)
	ui.set_color("font_color","PopupMenu",LIGHT)
	ui.set_color("font_hover_color","PopupMenu",GOLD)
	ui.set_stylebox("panel","PopupMenu",skin(Color("#222328"),Color("#414349"),10,8,8))
	ui.set_stylebox("hover","PopupMenu",skin(Color("#403629"),CLEAR,6,9,6))
	ui.set_constant("v_separation","PopupMenu",15)
	ui.set_stylebox("slider","HSlider",skin(Color("#3a3c43"),CLEAR,3,0,2.5))
	for state in ["grabber_area","grabber_area_highlight"]:
		ui.set_stylebox(state,"HSlider",skin(GOLD,CLEAR,3,0,2.5))
	for state in ["grabber","grabber_highlight"]:
		ui.set_icon(state,"HSlider",toggle_icon(true,true))
	for kind in ["CheckButton","CheckBox"]:
		ui.set_color("font_color",kind,LIGHT)
		ui.set_color("font_pressed_color",kind,LIGHT)
		ui.set_stylebox("focus",kind,skin(CLEAR,GOLD,5,0,0))
		for st in ["normal","hover","pressed","hover_pressed"]:
			ui.set_stylebox(st,kind,skin(CLEAR,CLEAR,0,1,1))
		ui.set_icon("checked",kind,toggle_icon(true))
		ui.set_icon("unchecked",kind,toggle_icon(false))
		ui.set_constant("h_separation",kind,10)
	theme = ui

func toggle_icon(on: bool, knob := false) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="20"><rect width="36" height="20" rx="10" fill="%s"/><circle cx="%d" cy="10" r="7" fill="%s"/></svg>' % [
		"#edc37e" if on else "#41434a", 26 if on else 10, "#211c14" if on else "#dadce2"]
	if knob:
		svg = '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18"><circle cx="9" cy="9" r="8" fill="#f1ca84" stroke="#181718" stroke-width="1.4"/></svg>'
	var img := Image.new()
	img.load_svg_from_string(svg,4.0)
	img.resize(img.get_width()/4,img.get_height()/4,Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

func skin(fill: Color, border: Color, radius: int, h_pad: float, v_pad: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1 if border.a > 0.0 else 0)
	box.set_corner_radius_all(radius)
	box.content_margin_left = h_pad
	box.content_margin_right = h_pad
	box.content_margin_top = v_pad
	box.content_margin_bottom = v_pad
	return box


func vbox(parent: Node, spacing := 12) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	parent.add_child(box)
	return box


func hbox(parent: Node, spacing := 12) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	parent.add_child(box)
	return box


func panel(parent: Node, fill := PANEL, h_pad := 23, v_pad := 19) -> PanelContainer:
	var item := PanelContainer.new()
	item.add_theme_stylebox_override("panel", skin(fill, OUTLINE, 12, h_pad, v_pad))
	parent.add_child(item)
	return item


func label(parent: Node, value: String, font_size := 15, color := LIGHT,
		mono := false, wrap := false) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	if font_size >= 20 and not mono:
		item.add_theme_font_override("font",heading_font)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = MOUSE_FILTER_IGNORE
	if mono:
		item.add_theme_font_override("font", mono_font)
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item


func icon(parent: Node, key: String, color := MUTED, px := 18) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = Symbols.get_icon(key,px)
	pic.modulate = color
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(pic)
	return pic

func button(parent: Node, value: String, action: Callable, kind := "normal", symbol := "") -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size.y = 42
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if action.is_valid():
		item.pressed.connect(action)
	if not symbol.is_empty():
		item.icon = Symbols.get_icon(symbol,18)
	if kind == "primary":
		item.add_theme_font_override("font",heading_font)
		item.add_theme_stylebox_override("normal",skin(GOLD,CLEAR,8,14,8))
		item.add_theme_stylebox_override("hover",skin(Color("#ffda96"),CLEAR,8,14,8))
		item.add_theme_stylebox_override("pressed",skin(Color("#dbaf67"),CLEAR,8,14,8))
		item.add_theme_stylebox_override("disabled",skin(Color("#66583f"),CLEAR,8,14,8))
		item.add_theme_color_override("font_disabled_color",Color("#e2d6c2"))
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			item.add_theme_color_override(state,Color("#201b13"))
	elif kind == "stop":
		item.add_theme_stylebox_override("normal",skin(Color("#341f23"),Color("#6c363b"),8,12,7))
		item.add_theme_stylebox_override("hover",skin(Color("#52272b"),RED,8,12,7))
		item.add_theme_stylebox_override("pressed",skin(Color("#80363b"),RED,8,12,7))
		item.add_theme_color_override("font_color",RED)
		item.add_theme_color_override("icon_normal_color",RED)
	elif kind == "flat":
		item.add_theme_stylebox_override("normal",skin(CLEAR,CLEAR,6,9,6))
		item.add_theme_stylebox_override("hover",skin(Color("#27292d"),CLEAR,6,9,6))
		item.add_theme_stylebox_override("pressed",skin(Color("#373838"),CLEAR,6,9,6))
		item.add_theme_color_override("font_color",MUTED)
	parent.add_child(item)
	return item

func centered_icon(control: Button) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = control.icon
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	control.icon = null
	control.add_child(pic)
	for state in ["normal","hover","pressed","disabled"]:
		var style := control.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left += 26
		control.add_theme_stylebox_override(state,style)
	control.resized.connect(position_icon.bind(control,pic))
	return pic

func position_icon(control: Button, pic: TextureRect) -> void:
	var font := control.get_theme_font("font")
	var text_width := font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
	pic.position = Vector2(round((control.size.x-text_width)*.5)-13,round((control.size.y-18)*.5))

func icon_button(parent: Node, symbol: String, action: Callable, hint: String, width := 42) -> Button:
	var b := button(parent,"",action,"normal",symbol)
	b.custom_minimum_size = Vector2(width,width)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = hint
	for state in ["normal","hover","pressed","disabled"]:
		var style := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = 5
		style.content_margin_right = 5
		b.add_theme_stylebox_override(state,style)
	return b

func padding(parent: Node, horiz: int, vert: int) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		m.add_theme_constant_override("margin_"+side,horiz if side in ["left","right"] else vert)
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	m.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(m)
	return m

func line(parent: Node, vert := false, tint := OUTLINE) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = tint
	bar.custom_minimum_size = Vector2(1,0) if vert else Vector2(0,1)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar

func gap(parent: Node, height: int) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(space)

func tag(parent: Node, title: String, col := GOLD) -> Label:
	var l := label(parent,title,11,col,true)
	var f := FontVariation.new()
	f.base_font = mono_font
	f.spacing_glyph = 1
	l.add_theme_font_override("font",f)
	return l

func clear_spacer(parent: Node, axis := "vertical") -> Control:
	var node := Control.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	if axis == "vertical":
		node.size_flags_vertical = SIZE_EXPAND_FILL
	else:
		node.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(node)
	return node


func build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shell := vbox(self,0)
	shell.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel",skin(RAIL,CLEAR,0,26,0))
	shell.add_child(bar)
	var head := hbox(bar,11)
	head.custom_minimum_size.y = 73
	icon(head,"logo",GOLD,38)
	label(head,"Rover Console",21)
	clear_spacer(head,"horizontal")
	var tabs := hbox(head,2)
	for screen in SCREENS:
		var tab := button(tabs,screen,select_screen.bind(screen),"flat",screen)
		tab.size_flags_vertical = SIZE_FILL
		tab.add_theme_constant_override("h_separation",9)
		nav[screen] = tab
	clear_spacer(head,"horizontal")
	identity_state = label(head,"",14,MUTED)
	identity_state.custom_minimum_size.x = 101
	identity_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var space := Control.new()
	space.custom_minimum_size.x = 8
	head.add_child(space)
	stop_button = button(head,"Stop all",stop_all,"stop","stop")
	stop_button.custom_minimum_size = Vector2(115,39)
	stop_button.size_flags_vertical = SIZE_SHRINK_CENTER
	stop_button.tooltip_text = "Stop all motors and disarm  (Esc)"
	line(shell)
	body_slot = Control.new()
	body_slot.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(body_slot)
	line(shell)
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel",skin(RAIL,CLEAR,0,27,0))
	shell.add_child(bottom)
	var foot := hbox(bottom,11)
	foot.custom_minimum_size.y = 40
	icon(foot,"usb",DIM,16)
	foot_link = label(foot,"",12,MUTED,true)
	label(foot," / ",12,Color("#52545b"),true)
	icon(foot,"chip",DIM,16)
	foot_can = label(foot,"",12,MUTED,true)
	label(foot," / ",12,Color("#52545b"),true)
	icon(foot,"motor",DIM,16)
	foot_count = label(foot,"",12,MUTED,true)
	clear_spacer(foot,"horizontal")
	label(foot,"ESC   Stop all",12,DIM,true)
	label(foot,"  /  ",12,Color("#52545b"),true)
	clock_label = label(foot,Time.get_time_string_from_system(),12,MUTED,true)

func select_screen(screen: String) -> void:
	if screen == current_screen:
		return
	release_motion()
	armed = false
	playing = false
	if current_page != null:
		body_slot.remove_child(current_page)
		current_page.queue_free()
	current_screen = screen
	for name_key in nav:
		var tab: Button = nav[name_key]
		var active: bool = name_key == screen
		for state in ["normal","hover","pressed"]:
			var style := skin(Color("#202125") if state != "normal" else CLEAR,CLEAR,0,15,0)
			style.border_color = GOLD if active else CLEAR
			style.border_width_bottom = 3
			tab.add_theme_stylebox_override(state,style)
		for prop in ["font_color","font_focus_color","icon_normal_color","icon_focus_color"]:
			tab.add_theme_color_override(prop,GOLD if active else MUTED)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",0)
	current_page = page
	body_slot.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	match screen:
		"Connect": build_connect(page)
		"Drive": build_drive(page)
		"Autonomous": build_mission(page)
		"Diagnostics": build_diagnostics(page)
	refresh_ui()

func inspector(parent: Node, width: int, pad: int) -> VBoxContainer:
	line(parent,true)
	var side := PanelContainer.new()
	side.custom_minimum_size.x = width
	side.add_theme_stylebox_override("panel",skin(RAIL,CLEAR,0,pad,22))
	parent.add_child(side)
	return vbox(side,0)

func badge(parent: Control, symbol: String) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = SIZE_SHRINK_BEGIN
	tile.custom_minimum_size = Vector2(50,50)
	tile.add_theme_stylebox_override("panel",skin(Color("#362f23"),Color("#53432a"),13,8,8))
	parent.add_child(tile)
	icon(tile,symbol,GOLD,27)

func build_connect(page: Control) -> void:
	var split := hbox(page,0)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	var hero := Studio.new()
	hero.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(hero)
	var info := vbox(hero,4)
	info.position = Vector2(37,33)
	var brand := hbox(info,10)
	var accent := line(brand,false,GOLD)
	accent.custom_minimum_size = Vector2(26,2)
	accent.size_flags_vertical = SIZE_SHRINK_CENTER
	tag(brand,"PURDUE ASME  /  ROBOTICS")
	label(info,"Six-wheel rover",35)
	var legend := hbox(hero,12)
	legend.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	legend.offset_left = 35
	legend.offset_right = -30
	legend.offset_top = -64
	legend.offset_bottom = -24
	icon(legend,"cube",GOLD,19)
	label(legend,"Rocker-bogie",14,MUTED)
	label(legend,"·",18,DIM)
	label(legend,"Capstan arm",14,MUTED)
	clear_spacer(legend,"horizontal")
	var explore := button(legend,"View in 3D",select_screen.bind("Autonomous"),"flat","view")
	explore.tooltip_text = "Inspect the rover in Autonomous"
	var stack := inspector(split,431,39)
	clear_spacer(stack)
	badge(stack,"port")
	gap(stack,15)
	label(stack,"Connect rover",34)
	gap(stack,5)
	label(stack,"Select the USB port for your ESP32-C3.",15,MUTED,false,true)
	gap(stack,22)
	label(stack,"Serial port",15)
	gap(stack,10)
	var row := hbox(stack,9)
	port_picker = OptionButton.new()
	port_picker.fit_to_longest_item = false
	port_picker.clip_text = true
	port_picker.custom_minimum_size = Vector2(215,47)
	port_picker.size_flags_horizontal = SIZE_EXPAND_FILL
	port_picker.item_selected.connect(func(_index: int) -> void: refresh_ui())
	row.add_child(port_picker)
	ui_refresh = icon_button(row,"refresh",refresh_ports,"Refresh USB ports",47)
	gap(stack,11)
	port_hint = label(stack,DEFAULT_PORT_MESSAGE,14,MUTED,false,true)
	port_hint.custom_minimum_size.y = 43
	port_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	gap(stack,8)
	connect_button = button(stack,"Connect ESP32",connect_serial,"primary","Connect")
	connect_button.custom_minimum_size.y = 48
	connect_icon = centered_icon(connect_button)
	disconnect_button = button(stack,"Disconnect",disconnect_serial,"stop","Connect")
	disconnect_button.custom_minimum_size.y = 48
	disconnect_icon = centered_icon(disconnect_button)
	disconnect_icon.modulate = RED
	button_gap = Control.new()
	button_gap.custom_minimum_size.y = 8
	stack.add_child(button_gap)
	connect_more = button(stack,"Open drive controls",select_screen.bind("Drive"),"primary","Drive")
	connect_more.custom_minimum_size.y = 47
	centered_icon(connect_more).modulate = BG
	gap(stack,20)
	line(stack)
	gap(stack,19)
	var demo_row := hbox(stack,9)
	icon(demo_row,"cube",GOLD,20)
	label(demo_row,"Demo mode",18).add_theme_font_override("font",heading_font)
	gap(stack,8)
	label(stack,"Explore the drive controls and 3D routes without connecting hardware.",14,MUTED,false,true)
	gap(stack,16)
	demo_button = button(stack,"Open demo mode",toggle_demo,"normal","play")
	demo_button.custom_minimum_size.y = 45
	demo_icon = centered_icon(demo_button)
	update_ports()
	refresh_ports()
	clear_spacer(stack)

func page_title(parent: Node, title: String, help: String) -> void:
	var row := hbox(parent,14)
	label(row,title,32)
	clear_spacer(row,"horizontal")
	label(row,help,14,MUTED)

func build_drive(page: Control) -> void:
	var layout := vbox(padding(page,31,21),17)
	page_title(layout,"Manual drive","Hold a direction to move. Release to stop.")
	var row := hbox(layout,18)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var left := panel(row,PANEL,23,18)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = .84
	var controls := vbox(left,10)
	var status := hbox(controls,9)
	var state := vbox(status,3)
	tag(state,"DRIVE STATE",DIM)
	drive_label = label(state,"Disarmed",21)
	clear_spacer(status,"horizontal")
	drive_arm = button(status,"Arm drive",toggle_arm,"primary")
	drive_arm.custom_minimum_size.x = 120
	gap(controls,2)
	line(controls)
	var speed_row := hbox(controls)
	label(speed_row,"Output limit",15)
	clear_spacer(speed_row,"horizontal")
	speed_label = label(speed_row,"%d%%" % speed,17,GOLD,true)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 21
	slider.min_value = 1
	slider.max_value = 20
	slider.step = 1
	slider.value = speed
	slider.value_changed.connect(func(value: float) -> void:
		speed = int(value)
		speed_label.text = "%d%%" % speed
		refresh_drive())
	controls.add_child(slider)
	clear_spacer(controls)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.size_flags_horizontal = SIZE_SHRINK_CENTER
	pad.add_theme_constant_override("h_separation",8)
	pad.add_theme_constant_override("v_separation",8)
	controls.add_child(pad)
	drive_buttons.clear()
	for key in ["","w","","a","s","d"]:
		if key == "":
			pad.add_child(Control.new())
			continue
		var direction := button(pad,key.to_upper(),Callable(),"normal",key)
		direction.add_theme_font_size_override("font_size",17)
		direction.add_theme_font_override("font",mono_font)
		direction.custom_minimum_size = Vector2(94,55)
		bind_hold(direction,key)
	map_note = label(controls,"",13,MUTED,false,true)
	map_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_note.custom_minimum_size.y = 32
	clear_spacer(controls)
	line(controls)
	var bench := hbox(controls,10)
	label(bench,"Bench test",15)
	clear_spacer(bench,"horizontal")
	for command in ["+","-"]:
		var hold := button(bench,"Jog " + ("+" if command == "+" else "−"),Callable())
		hold.custom_minimum_size = Vector2(98,38)
		hold.tooltip_text = "Hold to jog selected motors, including unassigned ones."
		bind_hold(hold,command)
	var right := panel(row,PANEL,23,18)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.16
	var motor_box := vbox(right,6)
	var title := hbox(motor_box)
	label(title,"Motor selection",22)
	clear_spacer(title,"horizontal")
	checked_count = label(title,"",13,GOLD,true)
	gap(motor_box,1)
	var legend := hbox(motor_box,12)
	for pair in [["Enable",65],["CAN ID",61],["Feedback",77],["Output",64],["Wheel group",140],["Reverse",68]]:
		var note := label(legend,pair[0],13,MUTED)
		note.custom_minimum_size.x = pair[1]
		if pair[0] == "Feedback":
			note.size_flags_horizontal = SIZE_EXPAND_FILL
	motor_checks.clear()
	motor_links.clear()
	output_values.clear()
	for i in range(6):
		line(motor_box)
		var motor_row := hbox(motor_box,12)
		motor_row.size_flags_vertical = SIZE_EXPAND_FILL
		var enabled := CheckButton.new()
		enabled.custom_minimum_size.x = 40
		var switch_cell := hbox(motor_row,0)
		switch_cell.custom_minimum_size.x = 65
		enabled.button_pressed = active_selection()[i]
		enabled.toggled.connect(change_selected.bind(i))
		enabled.tooltip_text = "Enable CAN ID %d" % (11+i)
		switch_cell.add_child(enabled)
		motor_checks.append(enabled)
		label(motor_row,str(11+i),16,LIGHT,true).custom_minimum_size.x = 61
		var feedback := label(motor_row,"—",13,MUTED,true)
		feedback.size_flags_horizontal = SIZE_EXPAND_FILL
		feedback.custom_minimum_size.x = 77
		motor_links.append(feedback)
		var output := label(motor_row,"—",14,DIM,true)
		output.custom_minimum_size.x = 64
		output.tooltip_text = "Commanded output for this motor"
		output_values.append(output)
		var side := OptionButton.new()
		side.custom_minimum_size = Vector2(140,34)
		side.size_flags_vertical = SIZE_SHRINK_CENTER
		side.add_theme_font_size_override("font_size",14)
		for label_text in ["Unassigned","Left","Right"]:
			side.add_item(label_text)
		side.select(get_side(i))
		side.item_selected.connect(change_side.bind(i))
		motor_row.add_child(side)
		var reverse := CheckButton.new()
		reverse.custom_minimum_size.x = 51
		var direction_cell := hbox(motor_row,0)
		direction_cell.custom_minimum_size.x = 68
		reverse.tooltip_text = "Invert CAN ID %d" % (11+i)
		reverse.button_pressed = demo_inverted[i] if demo else inverted[i]
		reverse.toggled.connect(change_inversion.bind(i))
		direction_cell.add_child(reverse)
	line(motor_box)
	label(motor_box,"Changing a motor setting disarms drive.",13,DIM)
	var preview := hbox(layout,12)
	icon(preview,"Autonomous",GOLD,21)
	label(preview,"Route previews",16)
	clear_spacer(preview,"horizontal")
	for index in [0,1,4]:
		if index < plan_requests.size():
			var item: Dictionary = plan_requests[index]
			button(preview,item.name,choose_mission.bind(index),"normal",item.kind)
	button(preview,"All routes",select_screen.bind("Autonomous"),"flat","d")

func bind_hold(control: Button, command: String) -> void:
	control.focus_mode = FOCUS_NONE
	control.button_down.connect(start_hold.bind(command))
	control.button_up.connect(end_hold)
	control.mouse_exited.connect(end_hold)
	control.add_theme_stylebox_override("pressed",skin(Color("#4e4029"),GOLD,8,14,7))
	drive_buttons.append(control)

func build_mission(page: Control) -> void:
	var split := hbox(page,0)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	var stage := Control.new()
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.clip_contents = true
	split.add_child(stage)
	mission_view = RoverView.new()
	stage.add_child(mission_view)
	mission_view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var modes := hbox(stage,4)
	modes.position = Vector2(23,23)
	camera_buttons.clear()
	for mode in ["Orbit","Follow","Top"]:
		var tab := button(modes,mode,mission_view.set_mode.bind(mode))
		tab.custom_minimum_size = Vector2(77,37)
		tab.add_theme_font_size_override("font_size",14)
		camera_buttons[mode] = tab
	mission_view.mode_changed.connect(camera_selected)
	camera_selected("Orbit")
	var controls := vbox(stage,7)
	controls.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	controls.offset_left = -62
	controls.offset_top = 23
	controls.offset_right = -23
	icon_button(controls,"plus",mission_view.change_zoom.bind(.85),"Zoom in",39)
	icon_button(controls,"minus",mission_view.change_zoom.bind(1.18),"Zoom out",39)
	icon_button(controls,"view",mission_view.set_mode.bind("Orbit"),"Reset camera",39)
	var hint := hbox(stage,10)
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	hint.offset_left = 26
	hint.offset_right = -26
	hint.offset_top = -54
	hint.offset_bottom = -20
	var tip := hbox(panel(hint,Color("#141519e6"),10,6),9)
	icon(tip,"cube",BLUE,17)
	label(tip,"Drag to orbit   /   Scroll to zoom",13,LIGHT)
	clear_spacer(hint,"horizontal")
	label(panel(hint,Color("#141519e6"),10,6),"0.25 m grid",12,LIGHT,true)
	var stack := inspector(split,378,27)
	var badge_row := hbox(stack,8)
	icon(badge_row,"Autonomous",GOLD,21)
	tag(badge_row,"AUTONOMOUS")
	clear_spacer(badge_row,"horizontal")
	mission_stage = label(badge_row,"READY",12,MINT,true)
	gap(stack,13)
	label(stack,"Route planner",31)
	gap(stack,16)
	label(stack,"Maneuver",14,MUTED)
	gap(stack,8)
	plan_picker = OptionButton.new()
	plan_picker.custom_minimum_size.y = 47
	plan_picker.fit_to_longest_item = false
	plan_picker.clip_text = true
	for item in plan_requests:
		plan_picker.add_item(item.name)
	plan_picker.select(plan_index)
	plan_picker.item_selected.connect(set_mission)
	stack.add_child(plan_picker)
	gap(stack,16)
	var status := vbox(panel(stack,INSET,17,15),14)
	var row := hbox(status,11)
	route_icon = icon(row,"forward",BLUE,25)
	var names := vbox(row,3)
	mission_title = label(names,"",17)
	mission_detail = label(names,"",13,MUTED)
	line(status)
	var stats := hbox(status,17)
	var distance := vbox(stats,6)
	distance.size_flags_horizontal = SIZE_EXPAND_FILL
	tag(distance,"DISTANCE",DIM)
	mission_metric = label(distance,"0.0 m",24,LIGHT,true)
	var heading := vbox(stats,6)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	tag(heading,"HEADING",DIM)
	mission_heading = label(heading,"000°",24,LIGHT,true)
	gap(stack,18)
	var times := hbox(stack)
	route_time = label(times,"",13,LIGHT,true)
	clear_spacer(times,"horizontal")
	duration_label = label(times,"",13,MUTED,true)
	gap(stack,3)
	mission_progress_bar = HSlider.new()
	mission_progress_bar.max_value = 1
	mission_progress_bar.step = .001
	mission_progress_bar.custom_minimum_size.y = 26
	mission_progress_bar.value_changed.connect(seek_mission)
	stack.add_child(mission_progress_bar)
	gap(stack,12)
	var actions := hbox(stack,9)
	mission_play = button(actions,"Play preview",toggle_preview,"primary","play")
	mission_play.custom_minimum_size.y = 47
	play_icon = centered_icon(mission_play)
	play_icon.modulate = BG
	mission_play.size_flags_horizontal = SIZE_EXPAND_FILL
	icon_button(actions,"reset",reset_preview,"Reset preview",47)
	clear_spacer(stack)
	gap(stack,12)
	line(stack)
	gap(stack,18)
	var note := hbox(stack,8)
	icon(note,"info",BLUE,17)
	tag(note,"SIMULATION ONLY",BLUE)
	gap(stack,7)
	label(stack,"Distance and heading are simulated. Previews never send drive commands.",14,MUTED,false,true)
	set_mission(plan_index)

func camera_selected(mode: String) -> void:
	for key in camera_buttons:
		var b: Button = camera_buttons[key]
		var active: bool = mode == key
		b.add_theme_stylebox_override("normal",skin(Color("#3b3427") if active else Color("#191b1fe8"),GOLD if active else Color("#45474e"),7,12,6))
		b.add_theme_color_override("font_color",GOLD if active else LIGHT)

func seek_mission(value: float) -> void:
	playing = false
	progress = value
	update_mission()

func build_diagnostics(page: Control) -> void:
	var layout := vbox(padding(page,31,23),17)
	page_title(layout,"Diagnostics","CAN counters show totals since ESP32 power-on.")
	var metrics := hbox(layout,13)
	diag_values.clear()
	for card in [["USB link","usb","usb"],["CAN state","state","chip"],["Motors seen","motors","motor"],
			["TX failures","failed","pulses"],["Bus errors","errors","warning"],["TX counter","tec","Diagnostics"]]:
		var cell := panel(metrics,PANEL,16,16)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		var stack := vbox(cell,15)
		var caption := hbox(stack,8)
		icon(caption,card[2],DIM,17)
		label(caption,card[0],14,MUTED)
		diag_values[card[1]] = label(stack,"—",21,LIGHT,true)
	var note := hbox(panel(layout,Color("#1c2026"),17,13),12)
	diag_icon = icon(note,"info",BLUE,19)
	diag_note = label(note,"",15,LIGHT,false,true)
	diag_note.size_flags_horizontal = SIZE_EXPAND_FILL
	diag_note.custom_minimum_size.y = 25
	var history := panel(layout,PANEL,21,16)
	history.size_flags_vertical = SIZE_EXPAND_FILL
	var feed := vbox(history,14)
	var title := hbox(feed,15)
	icon(title,"log",GOLD,22)
	label(title,"Event log",21)
	event_count = label(title,"",13,DIM,true)
	clear_spacer(title,"horizontal")
	diag_filter = CheckBox.new()
	diag_filter.text = "Warnings only"
	diag_filter.toggled.connect(func(_enabled: bool) -> void: paint_log())
	title.add_child(diag_filter)
	button(title,"Clear log",clear_log).custom_minimum_size.y = 35
	line(feed)
	diag_log = RichTextLabel.new()
	diag_log.add_theme_font_override("normal_font",mono_font)
	diag_log.add_theme_font_size_override("normal_font_size",14)
	diag_log.add_theme_color_override("default_color",LIGHT)
	diag_log.add_theme_constant_override("line_separation",10)
	diag_log.scroll_following = true
	diag_log.selection_enabled = true
	diag_log.size_flags_vertical = SIZE_EXPAND_FILL
	feed.add_child(diag_log)
	paint_log()

func refresh_ports() -> void:
	usb.start()
	usb.send({ "type": "list" })


func update_ports() -> void:
	if current_screen != "Connect":
		return
	var previous := current_port
	if port_picker.selected >= 0 and port_picker.item_count > 0:
		var metadata: Variant = port_picker.get_item_metadata(port_picker.selected)
		if metadata is String:
			previous = metadata
	port_picker.clear()
	for item in ports:
		var device: String = item["device"]
		port_picker.add_item(device)
		var index := port_picker.item_count - 1
		port_picker.set_item_metadata(index, device)
		port_picker.get_popup().set_item_tooltip(index, item.get("description", device))
		if device == previous:
			port_picker.select(index)
	if ports.is_empty():
		port_picker.add_item("No USB ports detected")
	else:
		if port_picker.selected == -1:
			port_picker.select(0)
		port_picker.tooltip_text = "Select the USB serial device that appears when you connect your ESP32."


func connect_serial() -> void:
	if port_picker.selected < 0:
		return
	var device: Variant = port_picker.get_item_metadata(port_picker.selected)
	if not device is String:
		return
	if demo:
		demo = false
		playing = false
	current_port = device
	p_state = "probe"
	p_message = "Opening " + current_port + "…"
	can.clear()
	last_fault = ""
	if not usb.send({ "type": "connect", "port": current_port }):
		p_state = "offline"
		p_message = "USB bridge unavailable. Refresh ports to retry."
	refresh_ui()


func disconnect_serial() -> void:
	release_motion()
	armed = false
	usb.send({ "type": "disconnect" })
	can.clear()
	p_state = "offline"
	p_message = "USB disconnected."
	refresh_ui()


func toggle_demo() -> void:
	disconnect_serial()
	demo = not demo
	if demo:
		log_event("info", "Demo mode enabled. Outputs are simulated.")
		select_screen("Drive")
	refresh_ui()


func on_usb(event: Dictionary) -> void:
	match event.get("type"):
		"bridge":
			if not event.get("available", false):
				p_message = "pyserial is unavailable in the selected Python environment."
				log_event("warn", p_message)
			else:
				usb.send({ "type": "list" })
		"ports":
			ports = event["ports"]
			update_ports()
		"link":
			p_state = event["state"]
			p_message = event["message"]
			if p_state != "ready":
				can.clear()
				if not demo:
					release_motion()
					armed = false
			log_event("warn" if p_state == "legacy" else "info", p_message)
		"can":
			var increased := not can.is_empty() and (
				int(event["failed"]) > int(can["failed"]) or int(event["errors"]) > int(can["errors"]))
			can = event
			can_received_at = Time.get_ticks_msec()
			var fault := can_fault()
			if not fault.is_empty() and fault != last_fault:
				log_event("warn", fault)
			elif fault.is_empty() and not last_fault.is_empty():
				log_event("info", "CAN feedback resumed.")
			if fault.is_empty() and increased and can_received_at - last_can_warning_at >= 2000:
				log_event("warn", "CAN errors increased. Totals: %d TX failures, %d bus errors." % [
					int(event["failed"]), int(event["errors"])])
				last_can_warning_at = can_received_at
			last_fault = fault
		"log":
			log_event(event["level"], event["message"])
			if armed and String(event["message"]).begins_with("Drive stopped") and not demo:
				release_motion()
				armed = false
	refresh_ui()


func can_fresh() -> bool:
	return not can.is_empty() and Time.get_ticks_msec() - can_received_at < 1450


func can_fault() -> String:
	match String(can.get("state", "")):
		"init_failed":
			return "CAN initialization failed on the ESP32."
		"bus_off":
			return "CAN bus-off. Check CAN wiring and power, then reboot the ESP32."
		"stopped", "recovering":
			return "CAN controller is " + String(can["state"]) + "."
	if int(can.get("tec", 0)) >= 96:
		return "CAN transmit error counter is high. Drive is inhibited."
	if int(can.get("mask", 0)) == 0 and not can.is_empty():
		return "No SPARK MAX feedback from IDs 11–16. Check controller power, CAN wiring, and IDs."
	return ""


func refresh_ui() -> void:
	var ready := p_state == "ready"
	var fresh := can_fresh() and ready
	var fault := fresh and not can_fault().is_empty()
	var color := DIM
	var status := "Offline"
	if demo:
		status = "Demo mode"
		color = GOLD
	elif ready:
		status = "CAN fault" if fault else ("Connected" if fresh else "Waiting for CAN")
		color = RED if fault else (MINT if fresh else AMBER)
	elif p_state in ["probe","legacy"]:
		status = "Connecting" if p_state == "probe" else "Legacy firmware"
		color = AMBER
	identity_state.text = "●  " + status
	identity_state.add_theme_color_override("font_color",color)
	foot_link.text = "USB  " + ("Simulated" if demo else ("ESP32-C3" if ready else status))
	foot_can.text = "CAN  " + ("Simulated" if demo else (str(can.get("state","")).replace("_"," ").capitalize() if fresh else "—"))
	foot_can.add_theme_color_override("font_color",RED if fault and not demo else MUTED)
	foot_count.text = "Motors  " + ("6 / 6" if demo else ("%d / 6" % count_seen() if fresh else "— / 6"))
	match current_screen:
		"Connect":
			var offline := p_state == "offline"
			ui_refresh.disabled = not offline
			port_picker.disabled = ports.is_empty() or not offline
			connect_button.disabled = ports.is_empty() or not offline
			connect_button.visible = offline
			connect_icon.modulate = Color("#eadfc8") if connect_button.disabled else BG
			disconnect_button.visible = not offline
			connect_more.visible = ready
			button_gap.visible = ready
			disconnect_button.text = "Cancel connection" if p_state == "probe" else "Disconnect"
			demo_button.text = "Exit demo mode" if demo else "Open demo mode"
			demo_button.disabled = not offline
			position_icon(demo_button,demo_icon)
			demo_icon.modulate = DIM if demo_button.disabled else LIGHT
			position_icon(disconnect_button,disconnect_icon)
			port_hint.text = p_message
			if offline and not ports.is_empty() and p_message == DEFAULT_PORT_MESSAGE:
				port_hint.text = "USB serial  ·  115200 baud"
			port_hint.add_theme_color_override("font_color",MINT if ready else MUTED)
		"Drive":
			refresh_drive()
		"Diagnostics":
			refresh_diagnostics()

func count_seen() -> int:
	var mask := int(can.get("mask",0))
	var seen := 0
	for i in range(6):
		seen += int((mask & (1<<i)) != 0)
	return seen

func active_selection() -> Array[bool]:
	return demo_selected if demo else selected


func get_side(index: int) -> int:
	return demo_sides[index] if demo else sides[index]


func selection_mask() -> int:
	var mask := 0
	var use := active_selection()
	for index in range(6):
		if use[index]:
			mask |= 1 << index
	return mask


func can_arm() -> bool:
	var selected_mask := selection_mask()
	if selected_mask == 0:
		return false
	if demo:
		return true
	return p_state == "ready" and can_fresh() and can_fault().is_empty() and (
		int(can.get("mask", 0)) & selected_mask) == selected_mask


func has_steering_map() -> bool:
	var groups := 0
	var use := active_selection()
	for index in range(6):
		if use[index]:
			var side := get_side(index)
			if side == 0:
				return false
			groups |= 1 << side
	return groups == 6


func refresh_drive() -> void:
	var healthy := can_arm()
	var steer := has_steering_map()
	checked_count.text = "%d / 6 selected" % active_selection().count(true)
	map_note.text = "Hold WASD or the arrow keys to drive." if steer else "Assign selected motors to both left and right groups to steer."
	var current_value := "Disarmed"
	var color := MUTED
	if armed:
		current_value = ("Moving · demo" if demo else "Drive active") if was_driving else (
			"Armed · demo" if demo else "Armed")
		color = MINT
	elif selection_mask() == 0:
		current_value = "Select a motor"
	elif not healthy:
		current_value = "Waiting for CAN" if p_state == "ready" else "Connect ESP32"
		color = AMBER
	drive_label.text = current_value
	drive_label.add_theme_color_override("font_color", color)
	drive_arm.text = "Disarm" if armed else "Arm drive"
	drive_arm.disabled = not armed and not healthy
	for i in range(drive_buttons.size()):
		drive_buttons[i].disabled = not armed or not healthy or (i < 4 and not steer)
		if i < 4:
			drive_buttons[i].tooltip_text = "Assign selected wheels to both sides to steer." if not steer else "Hold to drive."
			var command: String = ["w", "a", "s", "d"][i]
			if armed and was_driving and command in drive_action:
				drive_buttons[i].add_theme_stylebox_override("normal",drive_buttons[i].get_theme_stylebox("pressed"))
			else:
				drive_buttons[i].remove_theme_stylebox_override("normal")
	var mask := int(can.get("mask", 0)) if can_fresh() else 0
	var values: Array = drive_vector(drive_action) if armed and was_driving else [0,0,0,0,0,0]
	for i in range(motor_links.size()):
		var amount: int = values[i]
		output_values[i].text = ("%+d%%" % amount if amount != 0 else "0%") if active_selection()[i] else "—"
		output_values[i].add_theme_color_override("font_color",GOLD if amount != 0 else DIM)
		var seen := (mask & (1 << i)) != 0
		motor_links[i].text = "DEMO" if demo else ("● SEEN" if seen else "—")
		motor_links[i].add_theme_color_override("font_color", GOLD if demo else (MINT if seen else DIM))


func refresh_diagnostics() -> void:
	var fresh := can_fresh() and p_state == "ready"
	var usb_value: Label = diag_values["usb"]
	usb_value.text = "DEMO" if demo else ({
		"ready": "ONLINE", "probe": "PROBING", "legacy": "LEGACY" }.get(p_state,"OFFLINE"))
	usb_value.add_theme_color_override("font_color", GOLD if demo else (MINT if p_state == "ready" else MUTED))
	var state_value: Label = diag_values["state"]
	var state := String(can.get("state",""))
	state_value.text = "SIM" if demo else (state.replace("_"," ").to_upper() if fresh else "—")
	state_value.add_theme_font_size_override("font_size",16 if state_value.text.length()>9 else 21)
	state_value.add_theme_color_override("font_color",GOLD if demo else (RED if fresh and state != "running" else LIGHT))
	diag_values["motors"].text = "6 / 6" if demo else ("%d / 6" % count_seen() if fresh else "—")
	for metric in ["failed","errors","tec"]:
		var value := int(can.get(metric,0)) if fresh and not demo else 0
		diag_values[metric].text = str(value) if demo or fresh else "—"
		diag_values[metric].add_theme_color_override("font_color",AMBER if value>0 else LIGHT)
	var failure := can_fault()
	var alarm := fresh and not failure.is_empty() and not demo
	diag_icon.texture = Symbols.get_icon("warning" if alarm else "info")
	diag_icon.modulate = RED if alarm else BLUE
	diag_note.add_theme_color_override("font_color",RED if alarm else LIGHT)
	if demo:
		diag_note.text = "Demo mode uses simulated readings. Connect the ESP32 for live diagnostics."
	elif alarm:
		diag_note.text = failure
	elif fresh:
		diag_note.text = "Receiving CAN feedback from %d of 6 motor controllers." % count_seen()
	elif p_state == "ready":
		diag_note.text = "Waiting for current CAN data from the ESP32. Drive is disabled."
	else:
		diag_note.text = p_message

func log_event(level: String, message: String) -> void:
	log_entries.append({"time": Time.get_time_string_from_system(), "level": level, "message": message})
	if log_entries.size() > 220:
		log_entries.pop_front()
	if current_screen == "Diagnostics":
		paint_log()


func clear_log() -> void:
	log_entries.clear()
	paint_log()


func paint_log() -> void:
	diag_log.clear()
	var count := 0
	for entry in log_entries:
		if diag_filter.button_pressed and entry["level"] != "warn":
			continue
		count += 1
		diag_log.push_color(DIM)
		diag_log.add_text(entry["time"] + "     ")
		diag_log.pop()
		diag_log.push_color(AMBER if entry["level"] == "warn" else MINT)
		diag_log.add_text(String(entry["level"]).to_upper().rpad(5) + "  ")
		diag_log.pop()
		diag_log.add_text(String(entry["message"]) + "\n")
	event_count.text = str(count)
	if count == 0:
		diag_log.push_color(DIM)
		diag_log.add_text("No warnings in this session." if diag_filter.button_pressed else "No events to display.")
		diag_log.pop()

func change_selected(on: bool, index: int) -> void:
	release_motion()
	armed = false
	var use := active_selection()
	use[index] = on
	refresh_ui()


func change_side(side: int, index: int) -> void:
	release_motion()
	armed = false
	if demo:
		demo_sides[index] = side
	else:
		sides[index] = side
		save_profile()
	refresh_ui()


func change_inversion(on: bool, index: int) -> void:
	release_motion()
	armed = false
	if demo:
		demo_inverted[index] = on
	else:
		inverted[index] = on
		save_profile()
	refresh_ui()


func load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE_PATH) != OK:
		return
	for i in range(6):
		var key := str(i + 11)
		sides[i] = clampi(int(cfg.get_value("side", key, 0)), 0, 2)
		inverted[i] = bool(cfg.get_value("reverse", key, false))


func save_profile() -> void:
	var cfg := ConfigFile.new()
	for i in range(6):
		var key := str(i + 11)
		cfg.set_value("side", key, sides[i])
		cfg.set_value("reverse", key, inverted[i])
	if cfg.save(PROFILE_PATH) != OK:
		log_event("warn", "Wheel groups could not be saved.")


func toggle_arm() -> void:
	release_motion()
	armed = not armed and can_arm()
	refresh_ui()


func start_hold(action: String) -> void:
	if current_screen == "Drive" and armed and can_arm():
		held = action
		next_send = 0


func end_hold() -> void:
	if not held.is_empty():
		held = ""
		if keys.is_empty():
			release_motion()
			refresh_ui()


func release_motion() -> void:
	held = ""
	keys.clear()
	if not demo and p_state == "ready" and usb != null:
		usb.send({ "type": "stop" })
	was_driving = false
	drive_action = ""


func stop_all() -> void:
	release_motion()
	armed = false
	playing = false
	log_event("info", "Stop All pressed. Drive disarmed.")
	if current_screen == "Autonomous":
		update_mission()
	refresh_ui()


func get_direction() -> String:
	if not held.is_empty():
		return held
	var direction := ""
	if keys.has("w") != keys.has("s"):
		direction = "w" if keys.has("w") else "s"
	if keys.has("a") != keys.has("d"):
		direction += "a" if keys.has("a") else "d"
	return direction


func drive_vector(direction: String) -> Array[int]:
	var outputs: Array[int] = [0, 0, 0, 0, 0, 0]
	var bench := direction == "+" or direction == "-"
	if not bench and not has_steering_map():
		return outputs
	var throttle := int("w" in direction) - int("s" in direction)
	var steering := int("d" in direction) - int("a" in direction)
	var left := clampi(throttle + steering, -1, 1)
	var right := clampi(throttle - steering, -1, 1)
	var use := active_selection()
	for i in range(6):
		if use[i]:
			var output := (1 if direction == "+" else -1) if bench else (left if get_side(i) == 1 else right)
			var reverse := demo_inverted[i] if demo else inverted[i]
			outputs[i] = output * speed * (-1 if reverse else 1)
	return outputs


func drive_frame() -> void:
	if not armed:
		return
	if not can_arm():
		release_motion()
		armed = false
		log_event("warn", "Drive disarmed after loss of USB or selected-motor feedback.")
		refresh_ui()
		return
	var action := get_direction()
	var moving := not action.is_empty() and (action in ["+", "-"] or has_steering_map())
	if not moving:
		if was_driving:
			release_motion()
			refresh_ui()
		return
	var now := Time.get_ticks_msec()
	if now >= next_send or action != drive_action:
		if not demo and not usb.send({ "type": "drive", "values": drive_vector(action) }):
			release_motion()
			armed = false
			log_event("warn", "USB bridge could not accept a drive command.")
			refresh_ui()
			return
		next_send = now + 90
	if not was_driving or drive_action != action:
		drive_action = action
		was_driving = true
		refresh_drive()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.physical_keycode == KEY_ESCAPE and event.pressed and not event.is_echo():
		stop_all()
		get_viewport().set_input_as_handled()
		return
	if current_screen != "Drive" or not armed:
		return
	var mapping := {KEY_W: "w", KEY_UP: "w", KEY_A: "a", KEY_LEFT: "a",
		KEY_S: "s", KEY_DOWN: "s", KEY_D: "d", KEY_RIGHT: "d"}
	var action: String = mapping.get(event.physical_keycode, "")
	if action.is_empty():
		return
	if not event.is_echo():
		if event.pressed:
			keys[action] = true
			next_send = 0
		else:
			keys.erase(action)
	get_viewport().set_input_as_handled()


func choose_mission(index: int) -> void:
	plan_index = index
	select_screen("Autonomous")


func set_mission(index: int) -> void:
	plan_index = index
	playing = false
	progress = 0
	var plan: Dictionary = plan_requests[plan_index]
	var kind: String = plan["kind"]
	var distance: float = plan["distance"]
	mission_title.text = "Pivot turn" if kind == "turn" else (
		"Reverse" if kind == "reverse" else "Forward")
	plan_picker.select(index)
	mission_detail.text = "180° in place" if kind == "turn" else ("%s m straight" % str(distance).trim_suffix(".0"))
	route_icon.texture = Symbols.get_icon(kind,25)
	duration_label.text = "%.1f s" % float(plan.time)
	mission_view.show_route(kind, distance)
	update_mission()


func toggle_preview() -> void:
	if progress >= 1.0:
		progress = 0
	playing = not playing
	update_mission()


func reset_preview() -> void:
	playing = false
	progress = 0
	update_mission()


func update_mission() -> void:
	var plan: Dictionary = plan_requests[plan_index]
	var distance: float = plan["distance"]
	var kind: String = plan["kind"]
	var fraction := smoothstep(0.0, 1.0, progress)
	var yaw := PI * fraction if kind == "turn" else 0.0
	var z := distance * fraction * (1.0 if kind == "reverse" else -1.0)
	mission_view.apply_pose(Vector3(0, 0, z), yaw)
	mission_metric.text = "%.1f m" % absf(z)
	mission_heading.text = "%03d°" % roundi(rad_to_deg(yaw))
	mission_progress_bar.set_value_no_signal(progress)
	route_time.text = "%.1f s" % (progress * float(plan.time))
	play_icon.texture = Symbols.get_icon("pause" if playing else "play",18)
	mission_stage.add_theme_color_override("font_color",GOLD if playing or progress > 0.0 and progress < 1.0 else MINT)
	mission_stage.text = "RUNNING" if playing else (
		"COMPLETE" if progress >= 1.0 else ("PAUSED" if progress > 0.0 else "READY"))
	mission_play.text = "Pause preview" if playing else (
		"Replay preview" if progress >= 1.0 else ("Resume preview" if progress > 0.0 else "Play preview"))
	position_icon(mission_play,play_icon)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now >= next_status:
		next_status = now + 250
		clock_label.text = Time.get_time_string_from_system()
		if p_state == "ready" and not can_fresh():
			refresh_ui()
	if current_screen == "Drive":
		drive_frame()
	if playing and current_screen == "Autonomous":
		progress = minf(1.0, progress + delta / float(plan_requests[plan_index]["time"]))
		if progress >= 1.0:
			playing = false
		update_mission()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if armed:
			release_motion()
			armed = false
			refresh_ui()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(usb):
		release_motion()
		usb.shutdown()
		get_tree().quit()


func run_smoke_test() -> void:
	demo = true
	select_screen("Drive")
	toggle_arm()
	assert(armed)
	assert(drive_vector("w") == [speed, speed, speed, speed, speed, speed])
	assert(drive_vector("d") == [speed, speed, speed, -speed, -speed, -speed])
	change_selected(false, 1)
	assert(not armed and drive_vector("+")[1] == 0)
	choose_mission(0)
	toggle_preview()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(playing and progress > 0.0)
	stop_all()
	assert(not playing and not armed)
	set_mission(1)
	progress = 1.0
	update_mission()
	assert(mission_heading.text == "180°")
	select_screen("Diagnostics")
	assert(diag_values["usb"].text == "DEMO")
	await get_tree().create_timer(0.5).timeout
	assert(usb.bridge_available)
	usb.shutdown()
	print("ROVER_SMOKE_PASS")
	get_tree().quit()
