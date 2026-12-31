extends Control
## Animated cinematic main-menu backdrop drawn in code: dusk sky gradient,
## low sun glow, layered island/mountain silhouettes (with the broken
## bridge), sea shimmer and drifting fog bands. No external textures.

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _hash(n: float) -> float:
	var v := sin(n * 127.1 + 311.7) * 43758.5453
	return v - floor(v)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0:
		return
	# Sky gradient (dusk).
	var top := Color(0.13, 0.17, 0.22)
	var mid := Color(0.36, 0.38, 0.38)
	var horizon_col := Color(0.62, 0.53, 0.40)
	var bands := 28
	for i in range(bands):
		var t := float(i) / float(bands - 1)
		var col := top.lerp(mid, clampf(t * 1.6, 0.0, 1.0)).lerp(horizon_col, clampf((t - 0.55) * 2.2, 0.0, 1.0))
		draw_rect(Rect2(0, h * 0.62 * t, w, h * 0.62 / bands + 1.0), col)
	# Sun glow at the horizon.
	var sun_pos := Vector2(w * 0.70, h * 0.60)
	for r_value in [190.0, 130.0, 85.0, 48.0]:
		var radius: float = float(r_value)
		var alpha: float = 0.05 + (190.0 - radius) / 190.0 * 0.10
		draw_circle(sun_pos, radius * (h / 720.0 + 0.35), Color(0.95, 0.62, 0.32, alpha))
	draw_circle(sun_pos, 26.0 * (h / 720.0 + 0.35), Color(0.98, 0.78, 0.50, 0.85))
	# Far mountain silhouette.
	var far := PackedVector2Array()
	far.append(Vector2(0, h * 0.62))
	for i in range(25):
		var x := w * float(i) / 24.0
		var peak := 0.40 + _hash(float(i) * 3.1) * 0.16 + sin(float(i) * 0.9 + _time * 0.05) * 0.012
		far.append(Vector2(x, h * peak))
	far.append(Vector2(w, h * 0.62))
	draw_colored_polygon(far, Color(0.24, 0.28, 0.30, 0.9))
	# Mid island silhouette with ruined blocks and bridge stubs.
	var mid_pts := PackedVector2Array()
	mid_pts.append(Vector2(0, h * 0.66))
	for i in range(33):
		var x := w * float(i) / 32.0
		var y := h * (0.60 + _hash(float(i) * 7.7 + 4.0) * 0.05)
		mid_pts.append(Vector2(x, y))
	mid_pts.append(Vector2(w, h * 0.66))
	draw_colored_polygon(mid_pts, Color(0.15, 0.17, 0.16, 0.97))
	# Ruined building silhouettes on the left shore.
	for i in range(7):
		var bx := w * (0.04 + float(i) * 0.055)
		var bh := h * (0.05 + _hash(float(i) * 13.0) * 0.07)
		draw_rect(Rect2(bx, h * 0.645 - bh, w * 0.038, bh), Color(0.10, 0.11, 0.11, 0.95))
	# Broken bridge towers near centre-right.
	var bridge_x := w * 0.62
	draw_rect(Rect2(bridge_x - w * 0.05, h * 0.545, w * 0.016, h * 0.105), Color(0.12, 0.13, 0.13))
	draw_rect(Rect2(bridge_x + w * 0.045, h * 0.545, w * 0.016, h * 0.105), Color(0.12, 0.13, 0.13))
	draw_line(Vector2(bridge_x - w * 0.09, h * 0.575), Vector2(bridge_x - w * 0.034, h * 0.575), Color(0.12, 0.13, 0.13), 5.0)
	draw_line(Vector2(bridge_x + w * 0.061, h * 0.575), Vector2(bridge_x + w * 0.10, h * 0.575), Color(0.12, 0.13, 0.13), 5.0)
	# Sea.
	var sea_top := Color(0.16, 0.22, 0.24)
	var sea_bottom := Color(0.05, 0.08, 0.10)
	for i in range(14):
		var t := float(i) / 13.0
		draw_rect(Rect2(0, h * 0.66 + (h * 0.34) * t, w, h * 0.34 / 14.0 + 1.0), sea_top.lerp(sea_bottom, t))
	# Sun path shimmer on the water.
	for i in range(26):
		var y := h * (0.68 + float(i) * 0.011)
		var spread := 30.0 + float(i) * 7.0
		var cx := sun_pos.x + sin(_time * 1.7 + float(i) * 1.3) * spread * 0.35
		var len := spread * (0.7 + 0.3 * sin(_time * 2.3 + float(i) * 2.1))
		draw_rect(Rect2(cx - len * 0.5, y, len, 2.0), Color(0.85, 0.60, 0.34, 0.16))
	# Drifting fog bands.
	for i in range(5):
		var speed := 6.0 + float(i) * 3.0
		var fx := fmod(_time * speed + float(i) * w * 0.37, w + 500.0) - 250.0
		var fy := h * (0.52 + float(i) * 0.045)
		var fr := w * (0.16 + float(i) * 0.03)
		for j in range(7):
			draw_circle(Vector2(fx + float(j) * fr * 0.32, fy + sin(_time * 0.4 + float(i + j)) * 4.0), fr * 0.42, Color(0.72, 0.74, 0.72, 0.045))
	# Bottom vignette for menu legibility.
	for i in range(10):
		var t := float(i) / 9.0
		draw_rect(Rect2(0, h * (0.72 + 0.28 * t), w, h * 0.28 / 10.0 + 1.0), Color(0.02, 0.03, 0.03, 0.10 + t * 0.20))
