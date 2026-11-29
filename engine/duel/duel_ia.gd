## Qui joue à la place d'un combattant sans joueur (docs/SPEC-COMBAT-V3.md § 7), par des règles simples et lisibles,
## les mêmes pour tous, sans aucun hasard :
## - un monstre suit sa suite d'actions fixe (`sequence`), et fait son attaque de base quand l'action prévue n'est
##   pas disponible ;
## - la copie d'un personnage lance son ultime dès qu'il est prêt, son sort fort dès qu'il est rechargé, sinon le
##   sort standard disponible le plus utile, sinon son attaque de base.
class_name DuelIA
extends RefCounted


## L'action et la cible que joue ce combattant : {action, cible}.
static func choisir(e: DuelEtat, id: String, d: DuelDonnees) -> Dictionary:
	var c := e.c(id)
	var action := "base"
	var sequence: Array = c.get("sequence", [])
	if not sequence.is_empty():
		var prevue := str(sequence[int(c["pas"]) % sequence.size()])
		if DuelRegles.disponible(e, id, prevue, d):
			action = prevue
	else:
		var meilleure := 0.0
		for possible in DuelRegles.actions(e, id, d):
			var note := utilite(e, id, possible, d)
			if note > meilleure:
				meilleure = note
				action = possible
	return {"action": action, "cible": cible(e, id, action, d)}


## L'ennemi visé : celui à qui il reste le moins de vie (ou celui qui l'a provoqué).
static func cible(e: DuelEtat, id: String, action: String, d: DuelDonnees) -> String:
	var meilleur := ""
	for t in DuelRegles.cibles(e, id, action, d):
		if meilleur == "" or float(e.c(t)["pv"]) < float(e.c(meilleur)["pv"]):
			meilleur = t
	return meilleur


## Ce que vaut une action à cet instant : l'ultime avant tout, puis le sort fort, puis les sorts standards ; un soin
## ne vaut rien à pleine vie, une protection rien si on en a déjà une, une altération rien si la cible l'a déjà.
static func utilite(e: DuelEtat, id: String, action: String, d: DuelDonnees) -> float:
	var c := e.c(id)
	var a: Dictionary = c["kit"][action]
	var note: float = {"base": 1.0, "standard": 10.0, "fort": 100.0, "ultime": 1000.0}[DuelDonnees.categorie(action)]
	var ennemis := e.ennemis(id)
	var utile := false
	for ef in a.get("effets", []):
		var type := str(ef.get("type", ""))
		var nom := DuelDonnees.alteration_de(ef)
		match type:
			"degats":
				utile = true
				note += float(ef["valeur"]) * (float(ennemis.size()) if str(ef["cible"]) == "tous_les_ennemis" else 1.0) / 100.0
			"soin", "drain":
				if float(c["pv"]) < 0.8 * float(c["pv_max"]):
					utile = true
					note += 2.0
			"barriere":
				if float(c["barriere"]["valeur"]) <= 0.0:
					utile = true
					note += 1.0
			_:
				if nom == "":
					continue
				var deja := true
				if str(ef.get("cible", "")) == "soi":
					deja = e.a(id, nom)
				else:
					for t in ennemis:
						deja = deja and e.a(t, nom)
				if not deja:
					utile = true
					note += 1.5
	return note if utile else 0.0
