extends Control

const STUDIO := preload("res://assets/rover_studio.png")
const GOLD := Color("#eac27d")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101114"))
	var w := minf(size.x * 0.95, size.y * 1.015)
	var base := Vector2(size.x * 0.507, size.y * 0.52)
	var bounds := Rect2(base - Vector2(w * 0.5, w * .45), Vector2(w, w * .9))
	# Broad studio light and a fading engineering grid behind the render.
	for i in range(95, 0, -1):
		var r := float(i)/95
		draw_circle(base, w * r * .74, Color("#101114").lerp(Color("#393a3e"), (1.0-r)*(1.0-r)), true, -1, true)
	for i in range(1, ceili(size.x / 48.0)):
		var x := float(i * 48)
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1,1,1,.025))
	for i in range(1, ceili(size.y / 48.0)):
		var y := float(i * 48)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1,1,1,.025))
	for x in range(48, int(size.x), 192):
		for y in range(144, int(size.y), 192):
			var pt := Vector2(x,y)
			draw_line(pt-Vector2(3,0), pt+Vector2(3,0),Color(1,1,1,.16))
			draw_line(pt-Vector2(0,3), pt+Vector2(0,3),Color(1,1,1,.16))
	var center := base + Vector2(-.01,.18)*w
	draw_set_transform(center, 0, Vector2(1, .443))
	for r in [.464,.485]:
		draw_arc(Vector2.ZERO, w*r, 0, TAU, 192, Color(1,1,1,.135), 1.2, true)
	for i in range(120):
		var unit := Vector2.from_angle(TAU*i/120)
		draw_line(unit*w*.464, unit*w*(.484 if i%5==0 else .471), Color(GOLD,.65) if i%15==0 else Color(1,1,1,.24),1.25,true)
	for i in range(26,0,-1):
		draw_circle(Vector2.ZERO, w*(.07+.014*i), Color(0,0,0,.049))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for uv in [Vector2(.146,.695),Vector2(.343,.794),Vector2(.571,.92),Vector2(.827,.699),Vector2(.63,.59),Vector2(.47,.53)]:
		draw_set_transform(bounds.position+bounds.size*uv,0,Vector2(1,.42))
		for i in range(16,0,-1):
			draw_circle(Vector2.ZERO,w*(.008+i*.0051), Color(0,0,0,.092))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_texture_rect(STUDIO,bounds,false)
