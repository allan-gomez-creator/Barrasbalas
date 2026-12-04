extends Node3D
# Correccion 1 - Martín: efectos visuales de los golpes (VFX).
# Va en main.tscn y en el grupo "efectos". Los demás lo llaman con una línea,
# sin tocar este script, por ejemplo:
#     get_tree().call_group("efectos", "golpe", posicion)
#
#   golpe(posicion)         una tarjeta le pega a un barrista   (Allan, apuntar.gd)
#   expulsion(posicion)     un barrista sale expulsado          (Allan y Juan Manuel)
#   tacleo(posicion)        al árbitro le quitan energía        (Juan Manuel, personaje.gd)
#   botella_rota(posicion)  la botella o la bengala choca       (Juan Manuel, botella.gd)
#
# Corrección 8 - el aerosol: este nodo escucha solo la señal usos_cambio del
# aerosol del árbitro (aerosol.gd, de Juan Manuel; no se toca). Cuando lo usan,
# sale una onda de espuma blanca que muestra hasta dónde llega, y cada barrista
# cegado queda con espuma en la cara y estrellitas dando vueltas mientras dura.
# Si lo intentan usar sin cargas, sale un letrero de "SIN AEROSOL".
#
# Cada efecto crea partículas que se lanzan una sola vez y se borran solas.
# Los sprites son del Particle Pack de Kenney (CC0), en assets/kenney_particle_pack/.
# Son blancos: aquí se pintan del color de cada efecto.
# Se usa CPUParticles3D porque el juego va con el renderizador Compatibility
# (el que sirve para exportar a la Web).

const CARPETA = "res://assets/kenney_particle_pack/"

const AMARILLO = Color(1.0, 0.85, 0.3)      # el mismo amarillo tarjeta del halo del árbitro
const ROJO = Color(0.9, 0.12, 0.12)
const AMARILLO_LATA = Color(1.0, 0.8, 0.05)   # Corrección 4: la botella ahora es una lata amarilla

var mallas = {}   # nombre del sprite → QuadMesh con su material (se crean una sola vez)


func _ready():
	add_to_group("efectos")
	# Se espera un cuadro: así ya existe el árbitro con su aerosol.
	await get_tree().process_frame
	conectar_aerosol()


# ---------- Las 4 funciones que llaman los demás ----------

# Una tarjeta le pega a un barrista: destello amarillo pequeño y un tajo.
func golpe(posicion):
	chispazo(posicion, "star_06", 10, AMARILLO, 0.4, 2.0, 4.0, 0.4, 0.8, 0.0)
	chispazo(posicion, "scratch_01", 1, Color.WHITE, 0.25, 0.0, 0.0, 1.1, 1.1, 0.0)


# Un barrista sale expulsado: nube de humo, estrellas y la tarjeta roja que sube.
func expulsion(posicion):
	chispazo(posicion, "smoke_05", 12, Color(0.9, 0.9, 0.9), 0.9, 1.0, 2.5, 0.9, 1.6, 1.0)
	chispazo(posicion, "star_01", 8, AMARILLO, 0.5, 2.5, 5.0, 0.5, 0.9, 0.0)
	tarjeta_roja(posicion)


# Al árbitro le quitan energía: polvo y chispas rojas.
func tacleo(posicion):
	chispazo(posicion, "dirt_01", 12, Color(0.75, 0.6, 0.4), 0.6, 2.0, 4.0, 0.5, 0.9, -6.0)
	chispazo(posicion, "star_04", 8, ROJO, 0.45, 3.0, 5.0, 0.5, 0.8, 0.0)


# La lata choca: pedazos amarillos que caen y un chorro de espuma blanca.
func botella_rota(posicion):
	chispazo(posicion, "dirt_02", 14, AMARILLO_LATA, 0.7, 2.0, 4.5, 0.25, 0.5, -12.0)
	chispazo(posicion, "smoke_05", 6, Color(1.0, 0.98, 0.9), 0.5, 0.8, 1.8, 0.3, 0.6, -2.0)
	chispazo(posicion, "star_04", 4, Color.WHITE, 0.3, 1.0, 2.0, 0.5, 0.7, 0.0)


# ---------- Cómo se arma cada efecto ----------

# cantidad: cuántas partículas · vida: segundos que duran
# rapidez: entre qué velocidades salen (m/s) · tamano: entre qué tamaños (m)
# gravedad: m/s² hacia arriba (+) o hacia abajo (−)
func chispazo(posicion, sprite, cantidad, color, vida, rapidez_min, rapidez_max, tamano_min, tamano_max, gravedad):
	var p = CPUParticles3D.new()
	p.mesh = malla(sprite)
	p.amount = cantidad
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 1.0               # todas salen al mismo tiempo
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0                    # en todas las direcciones
	p.initial_velocity_min = rapidez_min
	p.initial_velocity_max = rapidez_max
	p.gravity = Vector3(0, gravedad, 0)
	p.damping_min = 2.0                 # frenan un poco, para que no salgan disparadas
	p.damping_max = 4.0
	p.scale_amount_min = tamano_min
	p.scale_amount_max = tamano_max
	p.angle_min = 0.0                   # cada una sale girada distinto
	p.angle_max = 360.0
	# Color: se mantiene hasta el 60 % de su vida y luego se vuelve transparente.
	var degradado = Gradient.new()
	degradado.set_color(0, color)
	degradado.set_color(1, Color(color, 0.0))
	degradado.add_point(0.6, color)
	p.color_ramp = degradado
	# Primero apagada y en su lugar; si no, alcanza a salir en el centro del mapa.
	p.emitting = false
	add_child(p)
	p.global_position = posicion
	p.restart()                         # ahora sí: sale todo de una vez
	# Se borra sola cuando terminan todas las partículas.
	get_tree().create_timer(vida + 0.3, false).timeout.connect(p.queue_free)


# Un cuadrado plano con el sprite, que siempre mira a la cámara.
func malla(sprite):
	if mallas.has(sprite):
		return mallas[sprite]
	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true    # así toma el color de cada efecto
	var ruta = CARPETA + sprite + ".png"
	if ResourceLoader.exists(ruta):
		material.albedo_texture = load(ruta)
	var quad = QuadMesh.new()
	quad.material = material
	mallas[sprite] = quad
	return quad


# La tarjeta roja del árbitro: aparece sobre el barrista, sube 1.2 m y se desvanece.
func tarjeta_roja(posicion):
	var material = StandardMaterial3D.new()
	material.albedo_color = ROJO
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad = QuadMesh.new()
	quad.size = Vector2(0.32, 0.45)
	quad.material = material
	var tarjeta = MeshInstance3D.new()
	tarjeta.mesh = quad
	add_child(tarjeta)
	tarjeta.global_position = posicion + Vector3(0, 0.6, 0)
	var animacion = create_tween().set_parallel(true)
	animacion.tween_property(tarjeta, "global_position", tarjeta.global_position + Vector3(0, 1.2, 0), 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animacion.tween_property(material, "albedo_color:a", 0.0, 0.9).set_delay(0.3)
	animacion.chain().tween_callback(tarjeta.queue_free)


# ---------- Corrección 8: el aerosol ----------
# El aerosol del árbitro es como la espuma que usan los árbitros de verdad:
# blanca. Al usarlo:
#   1. Una onda de espuma sale del árbitro y crece hasta su alcance (9 m):
#      así se ve hasta dónde llega.
#   2. Una nube de espuma sale para todos lados.
#   3. Cada barrista que queda ciego recibe espuma en la cara y tres
#      estrellitas que le dan vueltas en la cabeza mientras está ciego (3 s).
# Si se usa sin cargas, sale un letrero gris de "SIN AEROSOL".

const ESPUMA = Color(0.96, 0.98, 1.0)
const GRIS = Color(0.6, 0.62, 0.66)
const FUENTE_LETRERO = "res://assets/kenney_fonts/kenney_mini_square.ttf"

var aerosol = null        # el nodo Aerosol del árbitro
var usos_antes = -1
var ultimo_uso = -100     # cuadro de física en que se usó por última vez


func conectar_aerosol():
	var arbitro = get_tree().get_first_node_in_group("arbitro")
	if arbitro == null:
		return
	aerosol = arbitro.get_node_or_null("Aerosol")
	if aerosol == null or not aerosol.has_signal("usos_cambio"):
		aerosol = null
		return
	usos_antes = aerosol.get("usos")
	aerosol.usos_cambio.connect(_al_cambiar_aerosol)


# usos_cambio llega al usarlo (baja) y al recargarlo (sube): solo se rocía si bajó.
func _al_cambiar_aerosol(valor):
	if valor < usos_antes:
		ultimo_uso = Engine.get_physics_frames()
		rocio()
	usos_antes = valor


func rocio():
	var arbitro = aerosol.get_parent()
	var alcance = aerosol.get("alcance") if aerosol.get("alcance") != null else 9.0
	var segundos = aerosol.get("segundos_ciego") if aerosol.get("segundos_ciego") != null else 3.0
	var centro = arbitro.global_position + Vector3(0, 1.2, 0)
	onda(centro, alcance)
	chispazo(centro, "smoke_05", 18, ESPUMA, 0.9, 4.0, 9.0, 1.4, 2.4, 0.6)
	# Los mismos que ciega aerosol.gd: barristas a menos del alcance que se pueden cegar.
	for barrista in get_tree().get_nodes_in_group("barristas"):
		if barrista.has_method("cegar") \
				and barrista.global_position.distance_to(arbitro.global_position) <= alcance:
			cegado(barrista, segundos)


# Un anillo blanco, de frente a la cámara, que crece desde el árbitro hasta el alcance.
func onda(centro, radio):
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(ESPUMA, 0.75)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var anillo = TorusMesh.new()
	anillo.inner_radius = 0.93
	anillo.outer_radius = 1.0
	anillo.rings = 48
	anillo.material = material
	var malla_onda = MeshInstance3D.new()
	malla_onda.mesh = anillo
	add_child(malla_onda)
	malla_onda.global_position = centro
	malla_onda.rotation_degrees.x = 90.0           # el anillo queda parado, mirando a la cámara
	malla_onda.scale = Vector3.ONE * 0.3
	var animacion = create_tween().set_parallel(true)
	animacion.tween_property(malla_onda, "scale", Vector3.ONE * radio, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animacion.tween_property(material, "albedo_color:a", 0.0, 0.45).set_delay(0.15)
	animacion.chain().tween_callback(malla_onda.queue_free)


# Espuma en la cara del barrista y estrellitas dando vueltas mientras está ciego.
func cegado(barrista, segundos):
	var altura = 0.7 if barrista.is_in_group("aereos") else 2.0   # la lechuza vuela: su cabeza va más abajo
	chispazo(barrista.global_position + Vector3(0, altura, 0), "smoke_05", 6, ESPUMA, 0.9, 0.3, 1.0, 1.0, 1.5, 0.0)
	var mareo = Node3D.new()
	mareo.name = "MareoAerosol"
	barrista.add_child(mareo)          # va pegado al barrista: si se mueve, las estrellas lo siguen
	mareo.position = Vector3(0, altura + 0.55, 0)
	for i in 3:
		var estrella = MeshInstance3D.new()
		var quad = QuadMesh.new()
		quad.size = Vector2(0.6, 0.6)
		estrella.mesh = quad
		estrella.material_override = material_estrella()
		var angulo = TAU * i / 3.0
		estrella.position = Vector3(cos(angulo), 0, sin(angulo)) * 0.5
		mareo.add_child(estrella)
	var giro = mareo.create_tween().set_loops()
	giro.tween_property(mareo, "rotation:y", TAU, 0.7).from(0.0)
	# Se quita cuando se le pasa la ceguera (si lo expulsan antes, se va con él).
	get_tree().create_timer(segundos, false).timeout.connect(mareo.queue_free)


func material_estrella():
	var material = StandardMaterial3D.new()
	material.albedo_color = AMARILLO
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var ruta = CARPETA + "star_06.png"
	if ResourceLoader.exists(ruta):
		material.albedo_texture = load(ruta)
	return material


# Clic derecho sin cargas: aerosol.gd no avisa, así que se revisa aquí.
# Se esperan dos cuadros de física para que aerosol.gd alcance a gastar la carga;
# si no la gastó y está en 0, es que estaba vacío.
func _unhandled_input(event):
	if aerosol == null or not event.is_action_pressed("aerosol"):
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(aerosol):
		return
	var arbitro = aerosol.get_parent()
	if aerosol.get("usos") == 0 and Engine.get_physics_frames() - ultimo_uso > 3 and not arbitro.get("muerto"):
		sin_aerosol(arbitro.global_position + Vector3(0, 2.4, 0))


func sin_aerosol(posicion):
	chispazo(posicion + Vector3(0, -1.0, 0), "smoke_05", 4, GRIS, 0.5, 0.3, 0.8, 0.3, 0.5, 0.5)
	var letrero = Label3D.new()
	letrero.text = "SIN AEROSOL"
	letrero.font_size = 64
	letrero.pixel_size = 0.01
	letrero.outline_size = 16
	letrero.modulate = Color(0.85, 0.87, 0.9)
	letrero.outline_modulate = Color(0.05, 0.05, 0.08)
	letrero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	letrero.no_depth_test = true
	if ResourceLoader.exists(FUENTE_LETRERO):
		letrero.font = load(FUENTE_LETRERO)
	add_child(letrero)
	letrero.global_position = posicion
	var animacion = create_tween().set_parallel(true)
	animacion.tween_property(letrero, "global_position", posicion + Vector3(0, 0.8, 0), 0.9)
	animacion.tween_property(letrero, "modulate:a", 0.0, 0.5).set_delay(0.5)
	animacion.chain().tween_callback(letrero.queue_free)
