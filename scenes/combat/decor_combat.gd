## Le décor d'un combat, derrière l'arène vue de profil (assets/decors/<nom>/ : `mur.png`, le mur du fond, et
## `sol.png`, une dalle de sol vue du dessus, tous deux dessinés par PixelLab). Le mur est posé deux fois, en miroir
## autour du milieu de l'écran (il fait la moitié de sa largeur) ; le sol est la dalle répétée, couchée en perspective
## par un petit programme de dessin : large et nette en bas, serrée et sombre vers le mur. Affichage seulement.
class_name DecorCombat
extends Control

const MUR := "res://assets/decors/%s/mur.png"
const SOL := "res://assets/decors/%s/sol.png"
const NUIT := Color("0f0e17")
## De combien le sol fuit vers le mur (0 : vu du dessus) et l'écrasement d'une dalle en bas de l'écran.
const FUITE := 1.7
const ECRASEMENT := 0.62
const DESSIN_DU_SOL := """
shader_type canvas_item;
uniform sampler2D dalle : filter_nearest, repeat_enable;
uniform float colonnes = 4.2;
uniform float lignes = 10.0;
uniform float fuite = 0.9;
void fragment() {
	// UV.y : 0 au pied du mur, 1 en bas de l'arène. Plus on monte, plus le sol est loin.
	float loin = (1.0 + fuite) / (UV.y + fuite);
	vec2 uv = vec2((UV.x - 0.5) * loin * colonnes, loin * lignes);
	// La dalle se répète en miroir : jamais de raccord visible.
	uv = abs(fract(uv * 0.5) * 2.0 - 1.0);
	// Les joints s'adoucissent : le sol ne doit pas disputer le regard aux personnages.
	vec3 c = mix(vec3(0.43, 0.41, 0.40), texture(dalle, uv).rgb, 0.55) * 0.92;
	// Le fond s'assombrit et bleuit ; une nappe de lumière au milieu, là où l'on se bat ; l'ombre au pied du mur.
	c *= mix(vec3(0.36, 0.34, 0.52), vec3(1.0, 0.97, 0.93), smoothstep(0.0, 0.55, UV.y));
	float milieu = 1.0 - smoothstep(0.12, 0.8, distance(UV, vec2(0.5, 0.55)) * 1.25);
	c *= 0.78 + 0.46 * milieu;
	c *= mix(0.4, 1.0, smoothstep(0.0, 0.08, UV.y));
	COLOR = vec4(c, 1.0);
}
"""

var mur: Texture2D
var dalle: Texture2D
var sol: ColorRect
var horizon := 122.0


## Le décor de ce nom, ou null s'il n'est pas dessiné.
static func creer(nom: String) -> DecorCombat:
	if not ResourceLoader.exists(MUR % nom) or not ResourceLoader.exists(SOL % nom):
		return null
	var d := DecorCombat.new()
	d.mur = load(MUR % nom) as Texture2D
	d.dalle = load(SOL % nom) as Texture2D
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	d.sol = ColorRect.new()
	d.sol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var programme := Shader.new()
	programme.code = DESSIN_DU_SOL
	var matiere := ShaderMaterial.new()
	matiere.shader = programme
	matiere.set_shader_parameter("dalle", d.dalle)
	matiere.set_shader_parameter("fuite", FUITE)
	d.sol.material = matiere
	d.add_child(d.sol)
	return d


## Pose le décor : le pied du mur à `p_horizon`, le sol jusqu'à `bas`, sur toute la largeur.
func poser(p_horizon: float, bas: float, largeur: float) -> void:
	horizon = p_horizon
	position = Vector2.ZERO
	size = Vector2(largeur, bas)
	sol.position = Vector2(0, horizon)
	sol.size = Vector2(largeur, bas - horizon)
	var matiere := sol.material as ShaderMaterial
	# En bas de l'écran, une dalle se voit pixel pour pixel en largeur, écrasée en hauteur.
	matiere.set_shader_parameter("colonnes", largeur / float(dalle.get_width()))
	matiere.set_shader_parameter("lignes", sol.size.y / (float(dalle.get_height()) * ECRASEMENT) * (1.0 + FUITE))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, horizon), NUIT)
	var haut := horizon - float(mur.get_height())
	var gauche := size.x / 2.0 - float(mur.get_width())
	draw_texture(mur, Vector2(gauche, haut))
	# La seconde moitié : la même image, en miroir autour du milieu.
	draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture(mur, Vector2(gauche, haut))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Le haut s'assombrit, pour lire le tour, le chrono et « Quitter ».
	for i in range(6):
		draw_rect(Rect2(0, i * 9.0, size.x, 9.0), Color(NUIT, 0.72 - i * 0.11))
