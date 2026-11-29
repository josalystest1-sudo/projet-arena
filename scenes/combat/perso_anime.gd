## Les animations dessinées d'un personnage (assets/personnages/<sprite>/ : sa fiche, ses bandes d'images, sa
## flèche), pour l'arène du combat. Un personnage sans fiche garde son dessin provisoire (PixelSprites) : `pour()`
## rend alors null. Dans la fiche, « combat » règle une animation pour le combat, où un tour doit rester court :
## `de` (la première image jouée) et `ips` (sa cadence). Affichage seulement.
class_name PersoAnime
extends RefCounted

const FICHE := "res://assets/personnages/%s/fiche.json"
const BANDE := "res://assets/personnages/%s/anim/%s.png"
const FLECHE := "res://assets/personnages/%s/fleche.png"
## L'animation de repos, et celles qui tiennent leur dernière image.
const REPOS := "garde"
const TENUES := ["mort", "victoire"]

static var _connus := {}

var sprite := ""
var taille := Vector2i(128, 128)
## id → {images, ips, boucle, texture, de, fleche}.
var animations := {}
var fleche: Texture2D


## Les animations du sprite, ou null s'il n'en a pas (lues une seule fois).
static func pour(p_sprite: String) -> PersoAnime:
	if not _connus.has(p_sprite):
		_connus[p_sprite] = _charger(p_sprite)
	return _connus[p_sprite]


static func _charger(p_sprite: String) -> PersoAnime:
	var chemin := FICHE % p_sprite
	if p_sprite == "" or not FileAccess.file_exists(chemin):
		return null
	var lu = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if not lu is Dictionary:
		return null
	var p := PersoAnime.new()
	p.sprite = p_sprite
	p.taille = Vector2i(int(lu.get("taille", [128, 128])[0]), int(lu.get("taille", [128, 128])[1]))
	for a in lu.get("animations", []):
		var bande := BANDE % [p_sprite, str(a["id"])]
		if not ResourceLoader.exists(bande):
			continue
		var texture := load(bande) as Texture2D
		var combat: Dictionary = a.get("combat", {})
		var images := maxi(1, texture.get_width() / p.taille.x)
		p.animations[str(a["id"])] = {
			"images": images, "boucle": bool(a.get("boucle", false)), "texture": texture,
			"ips": float(combat.get("ips", a.get("ips", 10))), "de": clampi(int(combat.get("de", 0)), 0, images - 1),
			"fleche": a.get("fleche", {}),
		}
	if not p.animations.has(REPOS):
		return null
	if ResourceLoader.exists(FLECHE % p_sprite):
		p.fleche = load(FLECHE % p_sprite) as Texture2D
	return p


## La durée d'une animation en combat, en secondes (une boucle : un tour de boucle).
func duree(id: String) -> float:
	var x: Dictionary = animations[id]
	return float(int(x["images"]) - int(x["de"])) / float(x["ips"])


## L'image à montrer après `t` secondes : une boucle tourne, les autres s'arrêtent sur leur dernière image.
func image(id: String, t: float) -> int:
	var x: Dictionary = animations[id]
	var pas := int(floor(maxf(0.0, t) * float(x["ips"])))
	if bool(x["boucle"]):
		return pas % int(x["images"])
	return mini(int(x["de"]) + pas, int(x["images"]) - 1)


func finie(id: String, t: float) -> bool:
	return not bool(animations[id]["boucle"]) and t >= duree(id)


## L'instant où la flèche quitte la corde, en secondes depuis le début de l'animation en combat (-1 : pas de flèche).
func instant_fleche(id: String) -> float:
	var x: Dictionary = animations[id]
	if (x["fleche"] as Dictionary).is_empty():
		return -1.0
	return maxf(0.0, float(int(x["fleche"]["image"]) - int(x["de"]))) / float(x["ips"])


## Le point du sprite d'où part la flèche (son encoche), l'image tournée vers la droite.
func depart_fleche(id: String) -> Vector2:
	var f: Dictionary = animations[id]["fleche"]
	return Vector2(float(f.get("x", taille.x / 2.0)), float(f.get("y", taille.y / 2.0)))


func source(id: String, numero: int) -> Rect2:
	return Rect2(numero * taille.x, 0, taille.x, taille.y)
