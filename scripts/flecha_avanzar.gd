extends Control
# Martín: flecha roja de "¡AVANZA!" al terminar una oleada.
# Va en el HUD, a la derecha de la pantalla. Al terminar cada oleada revisa si
# hay una valla de la policía ABIERTA más adelante que el árbitro todavía no ha
# pasado (las vallas se abren tras las oleadas 3, 7 y 8). Si la hay, muestra la
# flecha apuntando hacia allá con el nombre de la zona, y la quita cuando el
# árbitro llega. Si la valla sigue cerrada no sale: así no lo manda contra ella.
# No toca el script de nadie: escucha la señal oleada_termina de las oleadas y
# lee la variable "abierta" de cada valla (grupo "barreras").

const ROJO = Color(0.92, 0.1, 0.12)
const BORDE = Color(0.05, 0.03, 0.04)

@export var pasar_valla = 1.5   # m más allá de la valla para dar la zona por alcanzada
@export var rebote = 8.0        # px que se mueve la flecha de ida y vuelta
@export var tamano_letra = 30

var arbitro = null
var valla = null        # la valla abierta hacia la que apunta la flecha
var izquierda = false   # true si la zona queda a la izquierda del árbitro
var zona = ""           # lo que dice debajo de "¡AVANZA!"
var t = 0.0


func _ready():
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # no tapa el disparo de tarjetas
	# Se espera un cuadro: así ya existen las oleadas y el árbitro.
	await get_tree().process_frame
	arbitro = get_tree().get_first_node_in_group("arbitro")
	var oleadas = get_tree().get_first_node_in_group("oleadas")
	if oleadas and oleadas.has_signal("oleada_termina"):
		oleadas.oleada_termina.connect(_al_terminar_oleada)
	if oleadas and oleadas.has_signal("victoria"):
		oleadas.victoria.connect(ocultar)
	if arbitro and arbitro.has_signal("murio"):
		arbitro.murio.connect(ocultar)


func _al_terminar_oleada(_n):
	# Las vallas se abren con esta misma señal: se espera un cuadro a que lo hagan.
	await get_tree().process_frame
	revisar()


# Busca la valla abierta más cercana por delante del árbitro y muestra la flecha.
func revisar():
	valla = valla_siguiente()
	if valla == null:
		ocultar()
		return
	izquierda = valla.global_position.x < arbitro.global_position.x
	zona = nombre_de_zona(valla)
	t = 0.0
	visible = true


func valla_siguiente():
	if arbitro == null or not is_instance_valid(arbitro) or arbitro.get("muerto"):
		return null
	var x = arbitro.global_position.x
	var mejor = null
	for v in get_tree().get_nodes_in_group("barreras"):
		if not v.get("abierta"):
			continue                                    # cerrada: por ahí no se puede pasar
		if v.global_position.x + pasar_valla <= x:
			continue                                    # ya la pasó
		if mejor == null or v.global_position.x < mejor.global_position.x:
			mejor = v
	return mejor


# "BarreraZona2" → "ZONA 2" · "BarreraTunel" → "AL TÚNEL"
func nombre_de_zona(v):
	var nombre = String(v.name).to_lower()
	if "tunel" in nombre:
		return "AL TÚNEL"
	var regex = RegEx.new()
	regex.compile("\\d+")
	var numero = regex.search(nombre)
	return "ZONA " + numero.get_string() if numero else ""


func ocultar():
	visible = false
	valla = null


func _process(delta):
	if not visible:
		return
	# Llegó: pasó la valla. Se revisa si queda otra zona abierta más adelante.
	if valla == null or not is_instance_valid(valla) \
			or arbitro.global_position.x > valla.global_position.x + pasar_valla:
		revisar()
		return
	t += delta
	queue_redraw()


# Todo se dibuja con código: un marco oscuro con borde amarillo (como el resto del
# HUD, para que se lea sobre las tribunas rojas), la flecha roja con borde blanco
# y debajo "¡AVANZA!" y el nombre de la zona.
func _draw():
	var ancho = size.x
	var marco = StyleBoxFlat.new()
	marco.bg_color = Color(0.05, 0.06, 0.11, 0.95)
	marco.border_color = Color(1, 0.85, 0.3)
	marco.set_border_width_all(3)
	marco.set_corner_radius_all(12)
	draw_style_box(marco, Rect2(Vector2.ZERO, size))

	var dx = sin(t * 6.0) * rebote          # va y viene hacia donde apunta
	var cy = 66.0
	var puntos = [
		Vector2(24, cy - 16), Vector2(88, cy - 16), Vector2(88, cy - 40),
		Vector2(140, cy), Vector2(88, cy + 40), Vector2(88, cy + 16), Vector2(24, cy + 16)]
	var forma = PackedVector2Array()
	for p in puntos:
		var x = p.x + dx
		if izquierda:
			x = ancho - x                        # espejo: apunta a la izquierda
		forma.append(Vector2(x, p.y))
	var contorno = forma.duplicate()
	contorno.append(forma[0])
	draw_polyline(contorno, Color(1, 1, 1), 8.0, true)   # borde blanco
	var brillo = 0.5 + 0.5 * sin(t * 8.0)          # la flecha titila entre rojo y rojo claro
	draw_colored_polygon(forma, ROJO.lerp(Color(1, 0.45, 0.4), brillo * 0.6))

	var fuente = get_theme_font("font", "Label")
	for linea in [["¡AVANZA!", 146.0, Color(1, 1, 1)], [zona, 180.0, Color(1, 0.85, 0.3)]]:
		if linea[0] == "":
			continue
		var pos = Vector2(0, linea[1])
		draw_string_outline(fuente, pos, linea[0], HORIZONTAL_ALIGNMENT_CENTER, ancho, tamano_letra, 8, BORDE)
		draw_string(fuente, pos, linea[0], HORIZONTAL_ALIGNMENT_CENTER, ancho, tamano_letra, linea[2])
