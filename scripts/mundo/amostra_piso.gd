class_name AmostraPiso
extends RefCounted
## O que há debaixo de uma roda. Reutilizado a cada passo para não alocar.

var pico := 0.6
var deslizando := 0.5
var rolamento := 0.02
var rigidez := 1.0
## Quanto é lama (0 a 1) e a profundidade dela (m).
var lama := 0.0
var profundidade_lama := 0.0
## Lâmina de água acima do chão (m).
var agua := 0.0
## Pesos para som, partícula e debug.
var asfalto := 0.0
var pedra := 0.0
var grama := 0.0
var terra := 1.0


func nome() -> String:
	if agua > 0.05:
		return "água"
	var maior := terra
	var texto := "terra"
	if asfalto > maior:
		maior = asfalto
		texto = "asfalto"
	if pedra > maior:
		maior = pedra
		texto = "pedra"
	if grama > maior:
		maior = grama
		texto = "grama"
	if lama > 0.15 and lama > maior * 0.5:
		texto = "lama"
	return texto
