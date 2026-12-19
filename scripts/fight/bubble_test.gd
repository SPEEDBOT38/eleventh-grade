extends Node2D
## dev: --scene=res://scripts/fight/bubble_test.gd --shot=1 --shotpath=...  one / two / three line bubbles, middle + both screen edges
const Ink = preload("res://scripts/art/ink.gd")
func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("e8c060"))
	var texts := ["Theek hai.", "Kabir! Miss me? ...nahi? Theek hai.", "HOMEWORK KIDHAR HAI? Mera homework kal tak submit karna tha, sir ne bola tha, ab kya bolun?"]
	var xs := [18.0, 320.0, 622.0]
	for i in 3:
		for j in 3:
			var cx: float = xs[j]
			var bottom := 80.0 + i * 100.0
			Ink.speech(self, cx, bottom, texts[i], 1.0, 6.0, 634.0, cx)
			draw_line(Vector2(cx - 3, bottom + 8), Vector2(cx + 3, bottom + 8), Color.RED, 1.0)
func _ready() -> void:
	queue_redraw()
