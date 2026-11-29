## L'état d'un duel (docs/SPEC-COMBAT-V3.md) : les combattants (PV, statistiques, kit, altérations, recharges, barre
## d'ultime, l'instant de leur prochain tour), le temps écoulé, le journal des événements, la graine et où en est le
## hasard. Sérialisable : le même état rejoué avec les mêmes choix donne le même combat.
class_name DuelEtat
extends RefCounted

## id → {id, camp, nom, classe, sprite, pv, pv_max, puissance, vitesse, critique, esquive, kit, passifs, barriere
## {valeur, tours}, alterations {nom → {tours, valeur, source}}, recharges {action → tours}, barre, ultime_lance,
## prochain, rang, pertes, immunite, ko, sequence, pas}.
var combattants := {}
var ordre: Array[String] = []
## Le temps du combat, en manches : un combattant de vitesse 100 joue toutes les 1,0.
var temps := 0.0
var niveau := 1
var graine := 0
## L'état du générateur de hasard après le dernier tirage (0 : rien n'a encore été tiré).
var hasard := 0
var tours := 0
## Celui dont le tour est ouvert et qui doit encore agir ("" : personne).
var en_cours := ""
var journal: Array = []
var fini := false
var vainqueur := ""
## La vie totale de chaque camp au début : la part enlevée à l'adversaire charge la barre d'ultime.
var vie_des_camps := {}


func c(id: String) -> Dictionary:
	return combattants[id]


func camp(id: String) -> String:
	return str(combattants[id]["camp"])


func vivant(id: String) -> bool:
	return combattants.has(id) and not bool(combattants[id]["ko"])


func vivants(p_camp: String) -> Array[String]:
	var liste: Array[String] = []
	for id in ordre:
		if camp(id) == p_camp and vivant(id):
			liste.append(id)
	return liste


func ennemis(id: String) -> Array[String]:
	return vivants("b" if camp(id) == "a" else "a")


func a(id: String, alteration: String) -> bool:
	return (combattants[id]["alterations"] as Dictionary).has(alteration)


func valeur(id: String, alteration: String) -> float:
	return float(combattants[id]["alterations"][alteration].get("valeur", 0.0)) if a(id, alteration) else 0.0


## La manche en cours, à partir de 1.
func manche() -> int:
	return int(floor(temps)) + 1


func copie() -> DuelEtat:
	return DuelEtat.depuis_dict(vers_dict())


func vers_dict() -> Dictionary:
	return {
		"combattants": combattants.duplicate(true), "ordre": ordre.duplicate(), "temps": temps, "niveau": niveau,
		# Des entiers de 64 bits : en texte, pour traverser le JSON sans perdre de chiffres.
		"graine": str(graine), "hasard": str(hasard), "tours": tours, "journal": journal.duplicate(true),
		"fini": fini, "vainqueur": vainqueur, "vie_des_camps": vie_des_camps.duplicate(true), "en_cours": en_cours,
	}


static func depuis_dict(dico: Dictionary) -> DuelEtat:
	var e := DuelEtat.new()
	e.combattants = (dico["combattants"] as Dictionary).duplicate(true)
	for id in dico["ordre"]:
		e.ordre.append(str(id))
	e.temps = float(dico["temps"])
	e.niveau = int(dico["niveau"])
	e.graine = int(str(dico["graine"]))
	e.hasard = int(str(dico["hasard"]))
	e.tours = int(dico["tours"])
	e.journal = (dico["journal"] as Array).duplicate(true)
	e.fini = bool(dico["fini"])
	e.vainqueur = str(dico["vainqueur"])
	e.vie_des_camps = (dico["vie_des_camps"] as Dictionary).duplicate(true)
	e.en_cours = str(dico.get("en_cours", ""))
	return e
