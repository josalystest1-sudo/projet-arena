## Le budget d'une action du duel (docs/SPEC-COMBAT-V3.md § 4) : son coût selon la grille de data/duel/regles.json
## (un point de dégâts coûte 1, un soin 0,9, une barrière 0,7, une altération son prix par tour ; ce qui touche tous
## les ennemis coûte 1,3 fois plus), comparé au budget de sa catégorie (attaque de base, sort standard, sort fort,
## ultime). Les trois sorts standards d'un kit ont ainsi la même puissance, et deux kits la même puissance totale.
class_name DuelBudget
extends RefCounted


static func cout(action: Dictionary, d: DuelDonnees) -> float:
	var couts: Dictionary = d.regles["couts"]
	var total := 0.0
	var degats := 0.0
	for ef in action.get("effets", []):
		var type := str(ef.get("type", ""))
		var tours := float(ef.get("tours", 1))
		var prix := 0.0
		match type:
			"degats":
				prix = float(ef["valeur"]) * float(couts["degats"])
				degats += float(ef["valeur"])
			"soin":
				prix = float(ef["valeur"]) * float(couts["soin"])
			"barriere":
				prix = float(ef["valeur"]) * float(couts["barriere"])
			"dot":
				prix = float(ef["par_tour"]) * tours * float(couts["dot"])
			"gardien":
				prix = float(ef["par_tour"]) * tours * float(couts["gardien"])
			"renfort", "affaiblissement":
				prix = float(ef["pourcent"]) * float(couts[type])
			"drain":
				prix = degats * float(ef["pourcent"]) / 100.0 * float(couts["drain"])
			"etat":
				prix = float(couts.get(str(ef["nom"]), 0.0)) * tours
			"egare", "purge", "dissipe":
				prix = float(couts[type])
		if str(ef.get("cible", "")) == "tous_les_ennemis":
			prix *= float(d.regles["multi_cible"])
		total += prix
	return total


static func budget(categorie: String, d: DuelDonnees) -> float:
	return float(d.regles["budgets"][categorie])


## Ce qui cloche dans une action ("" : elle tient dans le budget de sa catégorie, à la tolérance près).
static func faute(action_id: String, action: Dictionary, d: DuelDonnees) -> String:
	var attendu := float(action.get("budget", budget(DuelDonnees.categorie(action_id), d)))
	var reel := cout(action, d)
	if absf(reel - attendu) > attendu * float(d.regles["tolerance"]):
		return "%s (%s) coûte %.1f pour un budget de %.1f" % [str(action.get("nom", action_id)), action_id, reel, attendu]
	return ""


## Toutes les fautes de budget d'un kit.
static func fautes(kit: Dictionary, d: DuelDonnees) -> Array[String]:
	var liste: Array[String] = []
	for action_id: String in DuelDonnees.ACTIONS:
		if kit.has(action_id):
			var f := faute(action_id, kit[action_id], d)
			if f != "":
				liste.append(f)
	return liste
