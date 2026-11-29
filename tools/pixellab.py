# -*- coding: utf-8 -*-
"""Le lien avec PixelLab (https://www.pixellab.ai), le service qui dessine le pixel art du jeu.

    python tools/pixellab.py solde
    python tools/pixellab.py devis archer
    python tools/pixellab.py sprite archer [--graine 7] [--essai]

La clé du compte se lit dans la variable d'environnement PIXELLAB_SECRET, et nulle part ailleurs : elle n'est jamais
écrite dans un fichier, ni affichée. Chaque lot commence par lire le solde et l'affiche ; il s'arrête si le solde est vide.

`sprite <perso>` lit assets/personnages/<perso>/fiche.json (taille, style, description) et demande le sprite de base :
de 86 à 170 pixels, PixelLab rend quatre candidats d'un coup, rangés dans assets/personnages/<perso>/candidats/. Celui
que Gautier choisit devient assets/personnages/<perso>/base.png. `--essai` montre la demande sans rien dépenser.
`devis <perso>` dit ce que coûteront le sprite et chaque animation, en générations, sans rien dépenser. Un lot plus
cher que le solde n'est pas lancé.
"""
import argparse
import base64
import io
import json
import math
import os
import sys
import time
import urllib.error
import urllib.request

API = "https://api.pixellab.ai/v2"
VARIABLE = "PIXELLAB_SECRET"
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ATTENTE_MAX = 600  # secondes pour une génération
PAS = 5


# Le barème de la génération « Pro » (documentation de PixelLab, novembre 2026) : pour un côté jusqu'à N pixels,
# le prix de la demande en générations et le nombre de candidats rendus. Le prix ne monte pas avec la taille.
BAREME_SPRITE = [(32, 10, 64), (35, 15, 49), (41, 15, 36), (42, 15, 25), (50, 10, 25), (64, 10, 16), (84, 15, 9),
                 (85, 15, 16), (128, 10, 4), (170, 15, 4), (256, 10, 1), (341, 15, 1), (512, 25, 1)]
PIXELS_PAR_GENERATION = 65536  # une animation : largeur × hauteur × images ÷ 65 536, arrondi au-dessus


class Erreur(Exception):
    pass


def prix_sprite(taille):
    """(générations, candidats) pour un sprite de base de cette taille."""
    cote = max(int(taille[0]), int(taille[1]))
    for limite, prix, candidats in BAREME_SPRITE:
        if cote <= limite:
            return prix, candidats
    raise Erreur("Un sprite de %d pixels dépasse ce que PixelLab sait dessiner (512)." % cote)


def prix_animation(taille, images):
    return int(math.ceil(int(taille[0]) * int(taille[1]) * int(images) / float(PIXELS_PAR_GENERATION)))


def cle():
    valeur = os.environ.get(VARIABLE, "").strip()
    if not valeur:
        raise Erreur("La variable %s n'existe pas sur cette machine : PixelLab ne peut pas être appelé." % VARIABLE)
    return valeur


def appel(methode, chemin, corps=None):
    donnees = json.dumps(corps).encode("utf-8") if corps is not None else None
    requete = urllib.request.Request(API + chemin, data=donnees, method=methode)
    requete.add_header("Authorization", "Bearer " + cle())
    requete.add_header("Accept", "application/json")
    if donnees is not None:
        requete.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(requete, timeout=120) as reponse:
            return json.loads(reponse.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        texte = e.read().decode("utf-8", "replace")[:600]
        if e.code == 401:
            raise Erreur("PixelLab refuse la clé (401) : la valeur de %s n'est pas la bonne." % VARIABLE)
        if e.code == 402:
            raise Erreur("PixelLab dit que le solde ne suffit pas (402) : %s" % texte)
        raise Erreur("PixelLab a répondu %d sur %s : %s" % (e.code, chemin, texte))
    except urllib.error.URLError as e:
        raise Erreur("PixelLab est injoignable : %s" % e.reason)


def solde():
    """Le solde du compte : les générations de l'abonnement et les crédits en dollars."""
    r = appel("GET", "/balance")
    abo = r.get("subscription") or {}
    return {
        "generations": float(abo.get("generations") or 0),
        "total": float(abo.get("total") or 0),
        "plan": abo.get("plan") or abo.get("status") or "aucun",
        "usd": float((r.get("credits") or {}).get("usd") or 0),
    }


def texte_solde(s):
    return "%g générations sur %g (abonnement : %s) et %.2f $ de crédits" % (
        s["generations"], s["total"], s["plan"], s["usd"])


def verifier_solde(lot, prix=0):
    s = solde()
    print("Solde avant %s : %s." % (lot, texte_solde(s)))
    if s["generations"] <= 0 and s["usd"] <= 0:
        raise Erreur("Le solde est vide : rien n'est lancé.")
    if prix and s["usd"] <= 0 and s["generations"] < prix:
        raise Erreur("Ce lot coûte %d générations et il n'en reste que %g : rien n'est lancé." % (prix, s["generations"]))
    if prix:
        print("Ce lot coûtera %d générations (barème de PixelLab)." % prix)
    return s


def cout(avant, apres):
    morceaux = []
    if avant["generations"] != apres["generations"]:
        morceaux.append("%g génération(s)" % (avant["generations"] - apres["generations"]))
    if abs(avant["usd"] - apres["usd"]) > 1e-9:
        morceaux.append("%.3f $" % (avant["usd"] - apres["usd"]))
    return " et ".join(morceaux) if morceaux else "rien"


def attendre(tache):
    """Suit une tâche de fond jusqu'à sa fin et rend sa réponse."""
    debut = time.time()
    while True:
        r = appel("GET", "/background-jobs/" + tache)
        etat = r.get("status")
        if etat == "completed":
            return r.get("last_response") or {}
        if etat == "failed":
            raise Erreur("La génération a échoué : %s" % json.dumps(r.get("last_response"), ensure_ascii=False)[:400])
        if time.time() - debut > ATTENTE_MAX:
            raise Erreur("La génération %s n'a pas fini en %d s : elle tourne peut-être encore." % (tache, ATTENTE_MAX))
        place = (r.get("last_response") or {}).get("queue_position")
        print("  … en cours (%d s)%s" % (time.time() - debut, ", place %s dans la file" % place if place else ""), flush=True)
        time.sleep(PAS)


def images(reponse):
    """Toutes les images d'une réponse, où qu'elles soient rangées : des octets PNG."""
    trouvees = []

    def fouiller(x):
        if isinstance(x, dict):
            if isinstance(x.get("base64"), str):
                brut = x["base64"]
                trouvees.append(base64.b64decode(brut.split(",", 1)[1] if brut.startswith("data:") else brut))
                return
            for v in x.values():
                fouiller(v)
        elif isinstance(x, list):
            for v in x:
                fouiller(v)
        elif isinstance(x, str) and x.startswith("data:image"):
            trouvees.append(base64.b64decode(x.split(",", 1)[1]))

    fouiller(reponse)
    return trouvees


def forme(x):
    """La forme d'une réponse, sans ses images (pour comprendre une réponse inattendue)."""
    if isinstance(x, dict):
        return {k: ("<image>" if k == "base64" else forme(v)) for k, v in x.items()}
    if isinstance(x, list):
        return [forme(x[0]), "… × %d" % len(x)] if x else []
    if isinstance(x, str) and len(x) > 80:
        return x[:80] + "…"
    return x


def fiche(perso):
    chemin = os.path.join(RACINE, "assets", "personnages", perso, "fiche.json")
    if not os.path.exists(chemin):
        raise Erreur("Pas de fiche pour « %s » : %s manque." % (perso, chemin))
    with io.open(chemin, encoding="utf-8") as f:
        return json.load(f)


def demande_sprite(f, graine):
    corps = {
        "description": (f["description"] + " " + f.get("style", "")).strip(),
        "image_size": {"width": int(f["taille"][0]), "height": int(f["taille"][1])},
        "no_background": True,
    }
    if graine is not None:
        corps["seed"] = int(graine)
    return corps


def sprite(perso, graine, essai):
    f = fiche(perso)
    corps = demande_sprite(f, graine)
    if essai:
        print("Demande qui partirait (rien n'est dépensé) :")
        print(json.dumps(corps, ensure_ascii=False, indent=2))
        return
    avant = verifier_solde("le sprite de base de « %s »" % f["nom"], prix_sprite(f["taille"])[0])
    r = appel("POST", "/generate-image-v2", corps)
    tache = r.get("background_job_id")
    if not tache:
        raise Erreur("Réponse inattendue : %s" % json.dumps(forme(r), ensure_ascii=False))
    print("Génération lancée (%s)." % tache)
    reponse = attendre(tache)
    pngs = images(reponse)
    if not pngs:
        raise Erreur("Aucune image dans la réponse : %s" % json.dumps(forme(reponse), ensure_ascii=False)[:800])
    dossier = os.path.join(RACINE, "assets", "personnages", perso, "candidats")
    os.makedirs(dossier, exist_ok=True)
    marque = time.strftime("%m%d-%H%M")
    for i, png in enumerate(pngs, 1):
        chemin = os.path.join(dossier, "base_%s_%d.png" % (marque, i))
        with open(chemin, "wb") as sortie:
            sortie.write(png)
        print("  candidat %d : %s" % (i, os.path.relpath(chemin, RACINE).replace(os.sep, "/")))
    apres = solde()
    print("Coût du lot : %s. Solde après : %s." % (cout(avant, apres), texte_solde(apres)))


def devis(perso):
    """Ce que coûtera le banc d'essai d'un personnage, sans rien dépenser."""
    f = fiche(perso)
    prix, candidats = prix_sprite(f["taille"])
    print("%s, %d × %d pixels :" % (f["nom"], f["taille"][0], f["taille"][1]))
    print("  sprite de base : %d générations pour %d candidat(s)" % (prix, candidats))
    total = prix
    for a in f.get("animations", []):
        p = prix_animation(f["taille"], a["images"])
        total += p
        print("  %s (%d images) : %d" % (a["nom"], a["images"], p))
    print("  total, sans rien refaire : %d générations" % total)
    return total


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description="Le lien avec PixelLab.")
    sous = p.add_subparsers(dest="commande", required=True)
    sous.add_parser("solde", help="lire le solde du compte")
    d = sous.add_parser("devis", help="ce que coûtera le banc d'essai d'un personnage")
    d.add_argument("perso")
    s = sous.add_parser("sprite", help="le sprite de base d'un personnage (quatre candidats)")
    s.add_argument("perso")
    s.add_argument("--graine", type=int, default=None)
    s.add_argument("--essai", action="store_true", help="montrer la demande sans rien dépenser")
    a = p.parse_args()
    try:
        if a.commande == "solde":
            print("Solde : %s." % texte_solde(solde()))
        elif a.commande == "devis":
            devis(a.perso)
        elif a.commande == "sprite":
            sprite(a.perso, a.graine, a.essai)
    except Erreur as e:
        print("ARRÊT : %s" % e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
