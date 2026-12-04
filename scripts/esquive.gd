extends Node
# Avance 2 - Juan Manuel: esquive con Shift.
# Correccion 6 - Juan Manuel: el esquive se ve. Mientras dura, el arbitro brilla en celeste
# y va dejando copias transparentes que se borran (estela). Asi se nota que no recibe dano.
enum Estado { LISTO, ACTIVO, RECARGA }

@export var tecla = "esquivar"
@export var rapidez = 12.0	# m/s extra durante el esquive
@export var duracion = 0.3	# s que dura el impulso
@export var recarga = 1.5	# s de espera para volver a usarlo

@export_group("Efecto")
@export var cada_copia = 0.05	# s entre una copia de la estela y la siguiente
@export var vida_copia = 0.3	# s que tarda cada copia en borrarse
@export var color_copia = Color(0.35, 0.8, 1.0, 0.55)	# celeste transparente
@export var color_brillo = Color(0.6, 0.9, 1.0, 0.4)	# lo que se pinta encima del arbitro
@export var destellos_listo = 2	# veces que destella cuando el esquive se vuelve a cargar
@export var duracion_destello = 0.08	# s de cada destello (y lo mismo apagado)
@onready var pj = get_parent()

var estado = Estado.LISTO
var tiempo = 0.0
var reloj_copia = 0.0
var brillo: StandardMaterial3D


func _ready():
	brillo = material_transparente(color_brillo)


func _physics_process(delta):
	tiempo -= delta
	match estado:
		Estado.LISTO:
			if Input.is_action_just_pressed(tecla) and not pj.muerto:
				empezar()
		Estado.ACTIVO:
			reloj_copia -= delta
			if reloj_copia <= 0.0:
				dejar_copia()
				reloj_copia = cada_copia
			if tiempo <= 0.001:	# 0.001 y no 0: restar 1/60 no da exacto
				terminar()
		Estado.RECARGA:
			if tiempo <= 0.001:
				estado = Estado.LISTO
				avisar_listo()


func empezar():
	estado = Estado.ACTIVO
	tiempo = duracion
	var lado = -1.0 if pj.rotation.y > 0 else 1.0	# el personaje mira a +X con rotation.y = -90°
	pj.empuje = Vector3(rapidez * lado, 0, 0)
	pj.esquivando = true
	pj.accion = "sprint"
	pintar_brillo(true)
	dejar_copia()
	reloj_copia = cada_copia
	print("esquive")


func terminar():
	estado = Estado.RECARGA
	tiempo = recarga
	pj.empuje = Vector3.ZERO
	pj.esquivando = false
	pj.accion = ""
	pintar_brillo(false)


# ---------- El efecto ----------

# Pinta (o quita) el brillo celeste encima de todas las mallas del arbitro.
func pintar_brillo(si):
	for m in pj.get_node("Modelo").find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = brillo if si else null

# El esquive ya se cargo: el arbitro destella en celeste unas veces.
# Si el jugador esquiva mientras destella, se corta: manda el brillo del esquive.
func avisar_listo():
	for i in destellos_listo:
		pintar_brillo(true)
		await get_tree().create_timer(duracion_destello).timeout
		if estado == Estado.ACTIVO:
			return
		pintar_brillo(false)
		await get_tree().create_timer(duracion_destello).timeout
		if estado == Estado.ACTIVO:
			return


# Deja una copia del arbitro quieta, en la pose de este momento, que se borra sola.
func dejar_copia():
	var modelo = pj.get_node("Modelo")
	var copia = modelo.duplicate()
	for animador in copia.find_children("*", "AnimationPlayer", true, false):
		animador.free()	# la copia no se anima: se queda congelada
	get_tree().current_scene.add_child(copia)
	copia.global_transform = modelo.global_transform
	copia.visible = true
	# La misma pose: hueso por hueso, del esqueleto del arbitro al de la copia.
	var original = modelo.find_children("*", "Skeleton3D", true, false)
	var copiado = copia.find_children("*", "Skeleton3D", true, false)
	if original.size() > 0 and copiado.size() > 0:
		for i in original[0].get_bone_count():
			copiado[0].set_bone_pose(i, original[0].get_bone_pose(i))
	var mat = material_transparente(color_copia)
	for m in copia.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		m.material_overlay = null
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t = copia.create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, vida_copia)
	t.tween_callback(copia.queue_free)


func material_transparente(color):
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
