extends RefCounted
# Stroke icons share a 24-pixel grid. Keep vector sources together and cache textures.
const PATHS := {
	"Connect": '<path d="M14 3l7 7m-3-3 3-3m-5 8-5 5c-4 3-8-2-5-5l5-5zm-9 5-4 4"/>',
	"Drive": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2"/><path d="m3.3 10 7 1.4M20.7 10l-7 1.4M12 14v7"/>',
	"Autonomous": '<circle cx="5" cy="18" r="2.4"/><circle cx="18.5" cy="5.5" r="2.4"/><path d="M7.5 18H17a3 3 0 0 0 0-6H7a3.25 3.25 0 1 1 0-6.5h9"/>',
	"Diagnostics": '<path d="M2 12h5l3-9 4 18 3-9h5"/>',
	"usb": '<path d="M12 19V4m-2 2 2-3 2 3m-2 10-6-4V9m6 4 6-4V7"/><circle cx="12" cy="20" r="1.5"/><rect x="16.7" y="5.1" width="2.6" height="2.6"/><circle cx="6" cy="8" r="1.2"/>',
	"chip": '<rect x="5" y="5" width="14" height="14" rx="2"/><path d="M9 2v3m6-3v3m-6 14v3m6-3v3M2 9h3m-3 6h3m14 0h3m-3-6h3M9 9h6v6H9z"/>',
	"port": '<path d="M8 8V3h8v5M6 8h12v6c0 3-3 4-6 4s-6-1-6-4zm6 10v4m-3-10h6"/>',
	"refresh": '<path d="M20 10a8 8 0 0 0-14-4L3 9m0-6v6h6m-5 5a8 8 0 0 0 14 4l3-3m0 6v-6h-6"/>',
	"reset": '<path d="M4 10a8 8 0 1 1 1 7M4 4v6h6"/>',
	"stop": '<rect x="4" y="4" width="16" height="16" rx="4" stroke="none" fill="white"/>',
	"play": '<path d="M6.5 4a1 1 0 0 1 1.5-.85l13 8a1 1 0 0 1 0 1.7l-13 8A1 1 0 0 1 6.5 20Z" fill="white" stroke="none"/>',
	"pause": '<path d="M8 5v14m8-14v14" stroke-width="4"/>',
	"cube": '<path d="m12 2 9 5v10l-9 5-9-5V7zm0 20V12L3 7m9 5 9-5M7.5 4.5l9 5"/>',
	"view": '<path d="M3 8V3h5m8 0h5v5m0 8v5h-5m-8 0H3v-5"/><circle cx="12" cy="12" r="4"/>',
	"plus": '<path d="M4 12h16M12 4v16"/>',
	"minus": '<path d="M4 12h16"/>',
	"w": '<path d="M12 20V4m-7 7 7-7 7 7"/>',
	"s": '<path d="M12 4v16m-7-7 7 7 7-7"/>',
	"a": '<path d="M20 12H4m7-7-7 7 7 7"/>',
	"d": '<path d="M4 12h16m-7-7 7 7-7 7"/>',
	"chevron": '<path d="m6 9 6 6 6-6"/>',
	"pulses": '<path d="M3 20v-6m6 6V9m6 11V5m6 15V2"/>',
	"motor": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4"/><path d="M12 3v2m9 7h-2m-7 9v-2m-9-7h2"/>',
	"clock": '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
	"info": '<circle cx="12" cy="12" r="9"/><path d="M12 16v-5m0-3v-.2"/>',
	"forward": '<path d="M12 20V4m-6 6 6-6 6 6"/>',
	"reverse": '<path d="M12 4v16m-6-6 6 6 6-6"/>',
	"turn": '<path d="M19 20v-9a7 7 0 0 0-14 0v5m-4-4 4 4 4-4"/>',
	"cross": '<circle cx="12" cy="12" r="7"/><path d="M12 2v5m0 10v5M2 12h5m10 0h5"/>',
	"layers": '<path d="m12 3 10 5-10 5L2 8Zm-10 9 10 5 10-5M2 16l10 5 10-5"/>',
	"log": '<path d="M4 6l6 6-6 6m9 0h7"/>',
	"warning": '<path d="M12 3 1 21h22ZM12 10v4m0 3v.1"/>',
	"logo": '<path fill="white" stroke="none" d="M0 17 8 4h10l3 5-5 5 4 6h-5l-5-7 5-5h-5l-5.5 9zm10-6-6 9h5l3.5-5z"/><circle cx="22" cy="18.7" fill="white" stroke="none" r="1.4"/>'
}
static var textures: Dictionary = {}

static func get_icon(key: String, px := 19) -> Texture2D:
	var id := key + str(px)
	if not textures.has(id):
		var svg := '<svg width="24" height="24" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" fill="none">' + str(PATHS[key]) + '</svg>'
		var im := Image.new()
		im.load_svg_from_string(svg, float(px) / 6.0)
		im.resize(px, px, Image.INTERPOLATE_LANCZOS)
		textures[id] = ImageTexture.create_from_image(im)
	return textures[id]
