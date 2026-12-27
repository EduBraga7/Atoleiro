class_name MapaVale
extends Control
## O mapa de papel com nomes, rota marcada a lápis de cera, destino e o caminhão.

const IMAGEM := preload("res://assets/texturas/mapa_vale.png")
const METROS := 512.0
## nome, lugar (m), alinhamento (-1 esquerda, 0 meio, 1 direita)
const NOMES := [["Cooperativa", Vector2(-184, 133), 0], ["Ponte de madeira", Vector2(-6, -168), 0], ["Vau", Vector2(-6, 48), 0],
	["Brejo", Vector2(62, 84), 0], ["Barreiro de Cima", Vector2(196, -62), 0], ["Capela", Vector2(-168, -184), -1],
	["Posto de saúde", Vector2(204, 202), 0], ["Oficina", Vector2(-150, 212), 0], ["Posto Vereda", Vector2(-222, 212), 0], ["Rio Barreiro", Vector2(42, 214), -1]]

var rota := PackedVector2Array():
	set(v):
		rota = v
		queue_redraw()
var destino := Vector2.INF
## Posição e direção do caminhão no plano; INF esconde.
var caminhao := Vector2.INF
var frente := Vector2.UP


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _no_papel(p: Vector2) -> Vector2:
	return (p / METROS + Vector2(0.5, 0.5)) * size


func _draw() -> void:
	draw_rect(Rect2(Vector2(8, 10), size), Color(0, 0, 0, 0.35))
	draw_texture_rect(IMAGEM, Rect2(Vector2.ZERO, size), false)
	if rota.size() > 1:
		var pts := PackedVector2Array()
		for p in rota:
			pts.append(_no_papel(p))
		draw_polyline(pts, Color(0.70, 0.10, 0.05, 0.30), 17.0, true)
		draw_polyline(pts, Color(0.72, 0.13, 0.06, 0.92), 6.0, true)
	for n: Array in NOMES:
		_nome(n[0], _no_papel(n[1]), n[2])
	if destino != Vector2.INF:
		var d := _no_papel(destino)
		draw_circle(d, 15.0, Color(0.72, 0.13, 0.06))
		draw_circle(d, 10.0, Color("f0e4c4"))
		draw_circle(d, 5.0, Color(0.72, 0.13, 0.06))
	if caminhao != Vector2.INF:
		var c := _no_papel(caminhao)
		var lado := frente.orthogonal()
		draw_circle(c, 17.0, Color("f0e4c4"))
		draw_arc(c, 17.0, 0, TAU, 32, Color("1f4e63"), 3.0, true)
		draw_colored_polygon(PackedVector2Array([c + frente * 13.0, c - frente * 8.0 + lado * 8.5, c - frente * 4.0,
			c - frente * 8.0 - lado * 8.5]), Color("1f4e63"))


func _nome(texto: String, p: Vector2, lado: int) -> void:
	var tam := 24
	var largura := Papel.F_FORTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	p.x -= largura * 0.5 * (lado + 1)
	p.x = clampf(p.x, 14.0, size.x - largura - 14.0)
	draw_string_outline(Papel.F_FORTE, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 9, Color(0.93, 0.87, 0.72, 0.85))
	draw_string(Papel.F_FORTE, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Papel.TINTA)
