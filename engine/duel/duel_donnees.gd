## Les données du combat V3, le duel (docs/SPEC-COMBAT-V3.md) : data/duel/regles.json (recharges, budgets, bornes du
## hasard, mort subite, coûts), data/duel/alterations.json, et une classe par fichier (data/duel/classes/<id>.json,
## dans l'ordre de data/duel/classes.json). À côté de l'ancien combat : rien n'est partagé avec `Donnees`.
class_name DuelDonnees
extends RefCounted

const DOSSIER := "res://data/duel/"
const ACTIONS := ["base", "s1", "s2", "s3", "fort", "ultime"]
const CATEGORIES := {"base": "base", "s1": "standard", "s2": "standard", "s3": "standard", "fort": "fort", "ultime": "ultime"}

static var _defaut: DuelDonnees

var regles := {}
var alterations := {}
var classes := {}
var ordre_classes: Array[String] = []
var erreurs: Array[String] = []


static func defaut() -> DuelDonnees:
	if _defaut == null:
		_defaut = DuelDonnees.new()
		_defaut.charger()
	return _defaut


func charger() -> void:
	regles = _lire("regles.json")
	alterations = _lire("alterations.json")
	classes = {}
	ordre_classes = []
	for id in _lire("classes.json").get("ordre", []):
		var classe := _lire("classes/%s.json" % str(id))
		if classe.is_empty():
			continue
		classes[str(id)] = classe
		ordre_classes.append(str(id))
		_controler(str(id), classe)


func _lire(fichier: String) -> Dictionary:
	var chemin := DOSSIER + fichier
	if not FileAccess.file_exists(chemin):
		erreurs.append("%s manque" % fichier)
		return {}
	var lu = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if not lu is Dictionary:
		erreurs.append("%s n'est pas lisible" % fichier)
		return {}
	return lu


## Une classe a ses cinq statistiques et un kit complet ; chaque altération qu'elle pose existe.
func _controler(id: String, classe: Dictionary) -> void:
	for cle: String in ["nom", "pv", "puissance", "vitesse", "kit"]:
		if not classe.has(cle):
			erreurs.append("%s : « %s » manque" % [id, cle])
	var kit: Dictionary = classe.get("kit", {})
	for action: String in ACTIONS:
		if not kit.has(action):
			erreurs.append("%s : l'action « %s » manque" % [id, action])
			continue
		for effet in kit[action].get("effets", []):
			var nom := DuelDonnees.alteration_de(effet)
			if nom != "" and not alterations.has(nom):
				erreurs.append("%s, %s : l'altération « %s » n'existe pas" % [id, action, nom])


## L'altération que pose un effet, ou "".
static func alteration_de(effet: Dictionary) -> String:
	match str(effet.get("type", "")):
		"dot":
			return str(effet.get("sous_type", ""))
		"etat":
			return str(effet.get("nom", ""))
		"renfort", "affaiblissement", "gardien", "egare":
			return str(effet["type"])
	return ""


static func categorie(action: String) -> String:
	return str(CATEGORIES.get(action, "standard"))
