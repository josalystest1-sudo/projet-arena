## Les trois classes de preuve du duel (docs/REFONTE.md § 10, étape 5 ; docs/SPEC-COMBAT-V3.md) : Guerrier, Archer,
## Prêtre. Leurs kits tiennent dans le budget, leurs façons de tuer sont nettement différentes, et aucune n'écrase
## les autres (un garde-fou de construction, pas un équilibrage).
extends "res://tests/test_case.gd"

const Mesure := preload("res://tools/duel_mesure.gd")

var d := DuelDonnees.defaut()


func _a_effet(action: Dictionary, type: String) -> bool:
	for ef in action["effets"]:
		if str(ef["type"]) == type:
			return true
	return false


func test_trois_classes_de_preuve() -> void:
	assert_eq(d.erreurs.size(), 0, "les classes se lisent sans erreur : %s" % str(d.erreurs))
	assert_eq(d.ordre_classes, ["guerrier", "archer", "pretre"] as Array[String], "Guerrier, Archer, Prêtre")
	for id in d.ordre_classes:
		var classe: Dictionary = d.classes[id]
		var kit: Dictionary = classe["kit"]
		assert_eq(DuelBudget.fautes(kit, d).size(), 0, "%s : chaque action tient dans son budget : %s" % [id, str(DuelBudget.fautes(kit, d))])
		assert_true(str(classe["facon"]) != "", "%s : sa façon de tuer est dite" % id)
		assert_eq(classe["passifs"].size(), 1, "%s : un passif en classe de base" % id)
		# Trois sorts standards : un sur une cible, un de zone, un à effet.
		var zones := 0
		for action: String in ["s1", "s2", "s3"]:
			for ef in kit[action]["effets"]:
				if str(ef["cible"]) == "tous_les_ennemis":
					zones += 1
					break
		assert_eq(zones, 1, "%s : un seul de ses trois sorts standards est de zone" % id)
		for action: String in DuelDonnees.ACTIONS:
			assert_true(str(kit[action]["nom"]) != "" and str(kit[action]["texte"]) != "", "%s, %s : un nom et une phrase" % [id, action])
		assert_true(DuelRegles._frappe(kit["base"]), "%s : son attaque de base frappe" % id)
		# La fiche d'un combattant vient des données, sans les toucher.
		var fiche := DuelRegles.fiche(id, d)
		(fiche["kit"] as Dictionary).erase("s1")
		assert_true(kit.has("s1"), "%s : jouer ne touche pas aux données" % id)


func test_trois_facons_de_tuer() -> void:
	var guerrier: Dictionary = d.classes["guerrier"]
	var archer: Dictionary = d.classes["archer"]
	var pretre: Dictionary = d.classes["pretre"]
	# Le Guerrier encaisse et riposte : le plus de vie, une riposte, un bouclier, un coup qui assomme.
	assert_true(float(guerrier["pv"]) > float(archer["pv"]) and float(guerrier["pv"]) > float(pretre["pv"]), "le Guerrier a le plus de vie")
	assert_true(DuelRegles.passif(guerrier, "riposte") > 0.0, "il riposte")
	assert_true(_a_effet(guerrier["kit"]["s3"], "barriere") and _a_effet(guerrier["kit"]["fort"], "etat"), "il se protège et assomme")
	# L'Archer tire fort et vite : le plus rapide, le plus de critiques, un tir qu'on n'esquive pas, le feu.
	assert_true(float(archer["vitesse"]) > float(guerrier["vitesse"]) and float(archer["vitesse"]) > float(pretre["vitesse"]), "l'Archer est le plus rapide")
	assert_true(float(archer["critique"]) > float(pretre["critique"]), "il fait le plus de critiques")
	assert_true(bool(archer["kit"]["fort"].get("inesquivable", false)), "son tir chargé ne s'esquive pas")
	assert_true(_a_effet(archer["kit"]["s3"], "dot"), "sa flèche enflammée brûle")
	# Le Prêtre frappe et se soigne en même temps : trois de ses actions rendent de la vie, toutes frappent.
	var soins := 0
	for action: String in DuelDonnees.ACTIONS:
		assert_true(DuelRegles._frappe(pretre["kit"][action]), "le Prêtre frappe avec %s" % action)
		if _a_effet(pretre["kit"][action], "drain") or _a_effet(pretre["kit"][action], "soin"):
			soins += 1
	assert_true(soins >= 3, "et se soigne en frappant")
	assert_false(_a_effet(guerrier["kit"]["s1"], "drain") or _a_effet(archer["kit"]["s1"], "drain"), "lui seul")


## Les trois classes se valent à peu près, et un duel dure le temps voulu. Bornes larges : le réglage fin vient à
## l'étape 8 (simulateur), puis à l'équilibrage final.
func test_aucune_classe_n_ecrase_les_autres() -> void:
	for paire: Array in [["guerrier", "archer"], ["guerrier", "pretre"], ["archer", "pretre"]]:
		var m := Mesure.mesurer(str(paire[0]), str(paire[1]), 120, 1, d)
		assert_between(float(m["victoires"]), 0.3, 0.7, "%s contre %s : ni l'un ni l'autre n'écrase l'autre" % paire)
		assert_between(float(m["manches"]), 5.0, 12.0, "%s contre %s : un duel de 6 à 10 manches environ" % paire)
		assert_true(float(m["ultimes"]) > 0.5, "%s contre %s : l'ultime sert dans la plupart des duels" % paire)
	for id in d.ordre_classes:
		var miroir := Mesure.mesurer(id, id, 120, 1, d)
		assert_between(float(miroir["victoires"]), 0.35, 0.65, "%s contre lui-même : une chance sur deux" % id)
		assert_between(float(miroir["manches"]), 5.0, 15.5, "%s contre lui-même : la mort subite finit le duel au plus tard" % id)
	# Au niveau 35 comme au niveau 1 : la vie et les valeurs grandissent du même pas.
	var haut := Mesure.mesurer("guerrier", "archer", 60, 35, d)
	var bas := Mesure.mesurer("guerrier", "archer", 60, 1, d)
	assert_true(absf(float(haut["manches"]) - float(bas["manches"])) < 1.5, "un duel dure autant au niveau 35 qu'au niveau 1")
