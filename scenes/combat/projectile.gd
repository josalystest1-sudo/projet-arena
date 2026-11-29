## Un projectile qui vole d'un personnage à sa cible, dans l'arène du combat : le sprite de la flèche, tourné vers la
## cible, deux images fantômes derrière lui pour la vitesse ; chargé (une Clé), une lueur dorée et des étincelles en
## traînée. À l'arrivée il appelle `arrivee` puis disparaît. Affichage seulement.
class_name Projectile
extends Node2D

var texture: Texture2D
var depart := Vector2.ZERO
var cible := Vector2.ZERO
var duree := 0.12
var charge := false
var arrivee := Callable()
var _t := 0.0
var _fini := false


static func lancer(parent: Node, p_texture: Texture2D, p_depart: Vector2, p_cible: Vector2, p_duree: float, p_charge: bool, p_arrivee: Callable) -> Projectile:
	var p := Projectile.new()
	p.texture = p_texture
	p.depart = p_depart
	p.cible = p_cible
	p.duree = maxf(0.03, p_duree)
	p.charge = p_charge
	p.arrivee = p_arrivee
	p.position = p_depart
	p.rotation = (p_cible - p_depart).angle()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	if _fini:
		return
	_t += delta * UnitView.rythme
	position = depart.lerp(cible, clampf(_t / duree, 0.0, 1.0))
	queue_redraw()
	if _t >= duree:
		_fini = true
		if arrivee.is_valid():
			arrivee.call()
		queue_free()


func _draw() -> void:
	# L'origine est la pointe : la flèche s'arrête quand sa pointe touche la cible.
	var longueur := float(texture.get_width()) if texture != null else 30.0
	var haut := float(texture.get_height()) if texture != null else 3.0
	var pas := clampf((cible - depart).length() / maxf(0.03, duree) / 60.0, 14.0, 40.0)
	if charge:
		for k in range(3):
			draw_rect(Rect2(-longueur - pas * 2.0, -2.0 - k * 2.0, longueur + pas * 2.0, 4.0 + k * 4.0), Color(1.0, 0.78, 0.3, 0.16))
		for i in range(10):
			var recule := fmod(i * 0.37 + _t * 9.0, 1.0)
			draw_rect(Rect2(floorf(-longueur - recule * 90.0), floorf(sin(i * 1.7 + _t * 40.0) * (2.0 + recule * 8.0)), 2, 2), Color(1.0, 0.9, 0.55, 0.9 * (1.0 - recule)))
	if texture == null:
		draw_rect(Rect2(-longueur, -1, longueur, 2), Color("e0c380"))
		return
	var coin := Vector2(-longueur, -haut / 2.0)
	draw_texture(texture, coin + Vector2(-pas * 2.0, 0), Color(1, 1, 1, 0.12))
	draw_texture(texture, coin + Vector2(-pas, 0), Color(1, 1, 1, 0.3))
	draw_texture(texture, coin, Color(1.6, 1.4, 1.0) if charge else Color.WHITE)
