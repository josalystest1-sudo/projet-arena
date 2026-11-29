## Mesure du duel (docs/SPEC-COMBAT-V3.md) : chaque classe de data/duel/ contre chaque autre, jouées par DuelIA des
## deux côtés, sur n graines ; affiche la part de victoires de la première, la durée moyenne en manches et la part
## des ultimes lancés. Un garde-fou de construction, pas un équilibrage (il vient à l'étape 8, puis à la fin).
##   godot_console.exe --headless --path . --script res://tools/duel_mesure.gd -- [n] [niveau]
extends SceneTree


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var n := int(arguments[0]) if arguments.size() > 0 else 300
	var niveau := int(arguments[1]) if arguments.size() > 1 else 1
	var d := DuelDonnees.defaut()
	for erreur in d.erreurs:
		print("ERREUR ", erreur)
	for a in d.ordre_classes:
		for faute in DuelBudget.fautes(d.classes[a]["kit"], d):
			print("BUDGET ", a, " : ", faute)
	for a in d.ordre_classes:
		for b in d.ordre_classes:
			var m := mesurer(a, b, n, niveau, d)
			print("%s contre %s : %.1f %% de victoires, %.1f manches, %.0f %% des ultimes lancés" % [a, b, 100.0 * float(m["victoires"]), float(m["manches"]), 100.0 * float(m["ultimes"])])
	quit()


static func mesurer(a: String, b: String, n: int, niveau: int, d: DuelDonnees) -> Dictionary:
	var victoires := 0
	var manches := 0.0
	var ultimes := 0
	for graine in range(1, n + 1):
		var e := DuelRegles.nouveau([DuelRegles.fiche(a, d)], [DuelRegles.fiche(b, d)], niveau, graine, d)
		while not e.fini:
			var t := DuelRegles.debut_tour(e, d)
			if bool(t["joue"]):
				var x := DuelIA.choisir(e, str(t["id"]), d)
				DuelRegles.agir(e, str(t["id"]), str(x["action"]), str(x["cible"]), d)
		if e.vainqueur == "a":
			victoires += 1
		manches += float(e.manche())
		for id: String in ["a1", "b1"]:
			if bool(e.c(id)["ultime_lance"]):
				ultimes += 1
	return {"victoires": float(victoires) / float(n), "manches": manches / float(n), "ultimes": float(ultimes) / float(2 * n)}
