# -*- coding: utf-8 -*-
"""Le lien avec PixelLab (https://www.pixellab.ai), le service qui dessine le pixel art du jeu.

    python tools/pixellab.py solde
    python tools/pixellab.py devis archer
    python tools/pixellab.py animer archer [garde tir …] [--refaire] [--essai] [--appel lacher]
    python tools/pixellab.py squelette archer
    python tools/pixellab.py monter archer roulade garde
    python tools/pixellab.py sprite archer [--graine 7] [--essai]

La clé du compte se lit dans la variable d'environnement PIXELLAB_SECRET, et nulle part ailleurs : elle n'est jamais
écrite dans un fichier, ni affichée. Chaque lot commence par lire le solde et l'affiche ; il s'arrête si le solde est vide.

`sprite <perso>` lit assets/personnages/<perso>/fiche.json (taille, style, description) et demande le sprite de base :
de 86 à 170 pixels, PixelLab rend quatre candidats d'un coup, rangés dans assets/personnages/<perso>/candidats/. Celui
que Gautier choisit devient assets/personnages/<perso>/base.png. `--essai` montre la demande sans rien dépenser.
`animer <perso>` demande les animations de la fiche (toutes celles qui manquent, ou celles qu'on nomme), une par lot,
à partir de base.png : une bande d'images dans assets/personnages/<perso>/anim/<id>.png et sa carte de relief
<id>_relief.png (calculée ici, il faut Pillow). Une animation marquée « retour » finit sur la pose de départ.
`devis <perso>` dit ce que coûteront le sprite et chaque animation, en générations, sans rien dépenser. Un lot plus
cher que le solde n'est pas lancé.

Avec l'abonnement (Tier 1), une animation peut être posée image par image (`"methode": "squelette"` dans la fiche) :
`squelette <perso>` fait lire les articulations du sprite (squelette.json), tools/poses_<perso>.py écrit les poses de
chaque image (poses.json), et `animer` les fait dessiner (animate-with-skeleton-v3 : 15 images au plus par appel,
2 à 4 générations l'appel). C'est ce qui donne un arc vraiment levé ou une vraie roulade.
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


def relief(image):
    """La carte de relief d'un sprite (le même calcul que le banc d'essai, scenes/screens/banc_screen.gd) : la
    silhouette est bombée, les zones claires ressortent un peu. Rend une image RGBA de la même taille."""
    from PIL import Image
    l, h = image.size
    px = image.convert("RGBA").load()
    rayon = 6
    dedans = [[rayon if px[x, y][3] > 127 else 0 for x in range(l)] for y in range(h)]
    for _ in range(rayon):
        for y in range(h):
            ligne = dedans[y]
            for x in range(l):
                if ligne[x] == 0:
                    continue
                bas = min(ligne[x - 1] if x > 0 else 0, ligne[x + 1] if x < l - 1 else 0,
                          dedans[y - 1][x] if y > 0 else 0, dedans[y + 1][x] if y < h - 1 else 0, rayon)
                if bas + 1 < ligne[x]:
                    ligne[x] = bas + 1
    haut = [[0.0] * l for _ in range(h)]
    for y in range(h):
        for x in range(l):
            if dedans[y][x] > 0:
                r, g, b, _a = px[x, y]
                clair = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
                haut[y][x] = math.sqrt(dedans[y][x] / float(rayon)) * 0.75 + clair * 0.25
    carte = Image.new("RGBA", (l, h), (128, 128, 255, 0))
    sortie = carte.load()
    force = 2.2
    for y in range(h):
        for x in range(l):
            if dedans[y][x] == 0:
                continue
            gauche = haut[y][x - 1] if x > 0 else 0.0
            droite = haut[y][x + 1] if x < l - 1 else 0.0
            dessus = haut[y - 1][x] if y > 0 else 0.0
            dessous = haut[y + 1][x] if y < h - 1 else 0.0
            nx, ny, nz = (gauche - droite) * force, (dessous - dessus) * force, 1.0
            n = math.sqrt(nx * nx + ny * ny + nz * nz)
            sortie[x, y] = (int(round((nx / n * 0.5 + 0.5) * 255)), int(round((ny / n * 0.5 + 0.5) * 255)),
                            int(round((nz / n * 0.5 + 0.5) * 255)), 255)
    return carte


def bande(pngs, taille):
    """Les images d'une animation côte à côte, dans l'ordre : une bande de n × largeur."""
    from PIL import Image
    l, h = int(taille[0]), int(taille[1])
    resultat = Image.new("RGBA", (l * len(pngs), h), (0, 0, 0, 0))
    for i, png in enumerate(pngs):
        im = Image.open(io.BytesIO(png)).convert("RGBA")
        if im.size != (l, h):
            raise Erreur("Une image de l'animation fait %s au lieu de %s." % (im.size, (l, h)))
        resultat.paste(im, (i * l, 0))
    return resultat


def prix_squelette(images):
    """Une animation par squelette se paie au temps de calcul, donc au nombre d'images : 3 → 2, 8 → 3, 15 → 4."""
    return 2 if images <= 3 else 3 if images <= 8 else 4


def image_b64(chemin):
    with open(chemin, "rb") as b:
        return {"type": "base64", "base64": base64.b64encode(b.read()).decode("ascii"), "format": "png"}


def squelette(perso, refaire):
    """Fait lire à PixelLab le squelette du sprite de base (ses articulations, l'arme et la cape comprises) et le
    range dans assets/personnages/<perso>/squelette.json : `rig` (les articulations) et `garde` (où elles sont sur
    base.png). À relire à l'œil ensuite : une main mal placée se corrige à la main dans le fichier."""
    f = fiche(perso)
    dossier = os.path.join(RACINE, "assets", "personnages", perso)
    sortie = os.path.join(dossier, "squelette.json")
    if os.path.exists(sortie) and not refaire:
        raise Erreur("%s existe déjà (corrigé à la main ?) : ajouter --refaire pour le relire." % os.path.relpath(sortie, RACINE))
    avant = verifier_solde("le squelette de « %s »" % f["nom"], 1)
    r = appel("POST", "/estimate-custom-skeleton", {
        "images": [image_b64(os.path.join(dossier, "base.png"))], "description": f.get("apparence", ""),
        "action": "fight", "direction": f.get("direction", "east"), "view": "side"})
    reponse = attendre(r["background_job_id"])
    lignes = ["{", "\t\"direction\": %s," % json.dumps(f.get("direction", "east")), "\t\"vue\": \"side\",",
              "\t\"gabarit\": %s," % json.dumps("dog" if reponse.get("kind") == "four-legged" else "mannequin"), "\t\"rig\": ["]
    lignes += ["\t\t%s%s" % (json.dumps(x), "," if i < len(reponse["rig"]) - 1 else "") for i, x in enumerate(reponse["rig"])]
    lignes += ["\t],", "\t\"garde\": ["]
    pose = reponse["frames"][0]
    lignes += ["\t\t%s%s" % (json.dumps(x), "," if i < len(pose) - 1 else "") for i, x in enumerate(pose)]
    lignes += ["\t]", "}"]
    with io.open(sortie, "w", encoding="utf-8", newline="\n") as s:
        s.write("\n".join(lignes) + "\n")
    apres = solde()
    print("%d articulations : %s. Coût : %s." % (len(reponse["rig"]), os.path.relpath(sortie, RACINE).replace(os.sep, "/"), cout(avant, apres)))


def animer_par_squelette(perso, f, a, appels_voulus, essai):
    """Une animation posée image par image (assets/personnages/<perso>/poses.json, écrit par tools/poses_<perso>.py) :
    un ou plusieurs appels, chacun avec son apparence (une flèche encochée ou non, par exemple) et un squelette par
    image. Les images de chaque appel sont gardées dans build/pixellab/ : refaire un appel ne refait pas les autres.
    Rend la liste des images PNG de toute l'animation, ou None en essai."""
    dossier = os.path.join(RACINE, "assets", "personnages", perso)
    with io.open(os.path.join(dossier, "squelette.json"), encoding="utf-8") as s:
        sq = json.load(s)
    with io.open(os.path.join(dossier, "poses.json"), encoding="utf-8") as s:
        appels = json.load(s).get(a["id"])
    if not appels:
        raise Erreur("Pas de poses pour « %s » dans poses.json (lancer tools/poses_%s.py)." % (a["id"], perso))
    reserve = os.path.join(RACINE, "build", "pixellab", perso)
    os.makedirs(reserve, exist_ok=True)
    depart = image_b64(os.path.join(dossier, "base.png"))
    toutes = []
    for ap in appels:
        garde = os.path.join(reserve, "%s.%s.json" % (a["id"], ap["nom"]))
        poses = [[{"label": p[0], "x": p[1], "y": p[2], "z_index": p[3]} for p in image] for image in ap["images"]]
        a_faire = (ap["nom"] in appels_voulus) if appels_voulus else True
        if appels_voulus == [""] and not os.path.exists(garde):
            raise Erreur("« %s », appel « %s » : pas d'images en réserve, il faut d'abord le faire dessiner." % (a["nom"], ap["nom"]))
        if os.path.exists(garde) and not a_faire:
            with io.open(garde, encoding="utf-8") as s:
                toutes += [base64.b64decode(x) for x in json.load(s)]
            print("  « %s », appel « %s » : repris de la réserve." % (a["nom"], ap["nom"]))
            continue
        corps = {
            "description": f["apparence"] + ap.get("plus", ""), "action": ap["action"],
            "direction": sq.get("direction", "east"), "view": sq.get("vue", "side"),
            "first_frame": depart, "first_frame_keypoints": sq["garde"], "keypoints": poses, "rig": sq["rig"],
            "template_id": sq.get("gabarit", "mannequin"), "no_background": True, "seed": int(a.get("graine", f.get("graine", 7))),
        }
        prix = prix_squelette(len(poses))
        if essai:
            print("« %s », appel « %s » : %d images, %d générations ; apparence : %s" % (
                a["nom"], ap["nom"], len(poses), prix, corps["description"]))
            continue
        avant = verifier_solde("« %s », appel « %s » (%d images)" % (a["nom"], ap["nom"], len(poses)), prix)
        r = appel("POST", "/animate-with-skeleton-v3", corps)
        tache = r.get("background_job_id")
        if not tache:
            raise Erreur("Réponse inattendue : %s" % json.dumps(forme(r), ensure_ascii=False))
        print("Animation lancée (%s)." % tache)
        reponse = attendre(tache)
        pngs = images(reponse)
        if len(pngs) != len(poses):
            raise Erreur("%d images reçues pour %d poses : %s" % (len(pngs), len(poses), json.dumps(forme(reponse), ensure_ascii=False)[:600]))
        with io.open(garde, "w", encoding="utf-8") as s:
            json.dump([base64.b64encode(x).decode("ascii") for x in pngs], s)
        toutes += pngs
        print("  « %s », appel « %s » : %d images. Solde après : %s." % (a["nom"], ap["nom"], len(pngs), texte_solde(solde())))
    return None if essai else toutes


def _png(image):
    tampon = io.BytesIO()
    image.save(tampon, "PNG")
    return tampon.getvalue()


def monter(pngs, montage):
    """Le montage d'une animation : la liste des images à garder, dans l'ordre. Une entrée est le numéro d'une image
    dessinée, ou {"image": numéro, "tourne": angle, "coupe": [x0, y0, x1, y1], "sol": y} pour la faire tourner d'un,
    deux ou trois quarts de tour dans le sens des aiguilles (90, 180, 270 : sans perte en pixel art) ; `coupe` ne
    garde que cette partie de l'image avant de tourner, `sol` est la ligne où la poser ; elle reste centrée au même
    endroit. C'est ainsi qu'est faite la roulade : une boule dessinée proprement, qui tourne."""
    from PIL import Image
    quarts = {90: Image.ROTATE_270, 180: Image.ROTATE_180, 270: Image.ROTATE_90}
    sortie = []
    for entree in montage:
        if isinstance(entree, int):
            entree = {"image": entree}
        numero, angle = int(entree["image"]), int(entree.get("tourne", 0))
        if not 0 <= numero < len(pngs):
            raise Erreur("Le montage demande l'image %d : il n'y en a que %d." % (numero, len(pngs)))
        image = Image.open(io.BytesIO(pngs[numero])).convert("RGBA")
        if angle:
            if angle not in quarts:
                raise Erreur("Le montage ne tourne que par quarts de tour (90, 180, 270), pas de %d." % angle)
            if entree.get("coupe"):
                partie = Image.new("RGBA", image.size, (0, 0, 0, 0))
                boite = tuple(int(v) for v in entree["coupe"])
                partie.paste(image.crop(boite), boite[:2])
                image = partie
            boite = image.getbbox()
            corps = image.crop(boite).transpose(quarts[angle])
            tournee = Image.new("RGBA", image.size, (0, 0, 0, 0))
            x = (boite[0] + boite[2]) // 2 - corps.width // 2
            sol = int(entree.get("sol", boite[3]))
            tournee.alpha_composite(corps, (max(0, min(image.width - corps.width, x)), max(0, sol - corps.height)))
            image = tournee
        sortie.append(_png(image))
    return sortie


def _vert(p):
    """Le vert de la capuche (vif ou sombre), par opposition au visage, au foulard et à l'ombre."""
    r, g, b, a = p
    return a > 127 and ((g > 60 and g > r + 15 and g > b + 15) or (max(r, g, b) >= 45 and g > r + 6 and g > b + 6))


def stabiliser_visage(pngs, visage):
    """PixelLab redessine le visage à chaque image, un peu différemment : dans une boucle lente (la garde), il
    scintille. On garde donc le visage d'une seule image (`image`), celui qui est dans `boite` [x0, y0, x1, y1] et
    qui n'est pas du vert de la capuche, et on le recolle sur toutes les autres, décalé comme la capuche a bougé."""
    from PIL import Image
    images = [Image.open(io.BytesIO(p)).convert("RGBA") for p in pngs]
    modele = images[int(visage["image"])]
    x0, y0, x1, y1 = [int(v) for v in visage["boite"]]
    pm = modele.load()
    masque = [(x, y) for y in range(y0, y1) for x in range(x0, x1) if pm[x, y][3] > 127 and not _vert(pm[x, y])]
    reperes = [(x, y) for y in range(max(0, y0 - 8), min(modele.height, y1 + 5))
               for x in range(max(0, x0 - 8), min(modele.width, x1 + 6)) if _vert(pm[x, y])]
    sortie = []
    for image in images:
        px = image.load()
        meilleur, ecart_min = (0, 0), None
        for dy in range(-4, 5):
            for dx in range(-4, 5):
                ecart = 0
                for x, y in reperes:
                    u, v = x + dx, y + dy
                    if 0 <= u < image.width and 0 <= v < image.height:
                        a, b = pm[x, y], px[u, v]
                        ecart += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) + (255 if b[3] < 128 else 0)
                    else:
                        ecart += 765
                if ecart_min is None or ecart < ecart_min:
                    meilleur, ecart_min = (dx, dy), ecart
        dx, dy = meilleur
        for x, y in masque:
            u, v = x + dx, y + dy
            if 0 <= u < image.width and 0 <= v < image.height:
                px[u, v] = pm[x, y]
        sortie.append(_png(image))
    return sortie


def finir_animation(a, pngs):
    """Le montage et la retouche du visage que la fiche demande pour cette animation."""
    if a.get("montage"):
        pngs = monter(pngs, a["montage"])
    if a.get("visage"):
        pngs = stabiliser_visage(pngs, a["visage"])
    return pngs


def ranger_animation(perso, f, a, pngs):
    """Écrit la bande d'images d'une animation et sa carte de relief."""
    from PIL import Image
    dossier = os.path.join(RACINE, "assets", "personnages", perso)
    sortie = os.path.join(dossier, "anim", a["id"] + ".png")
    couleur = bande(pngs, f["taille"])
    couleur.save(sortie)
    l = int(f["taille"][0])
    cartes = Image.new("RGBA", couleur.size, (128, 128, 255, 0))
    for k in range(len(pngs)):
        cartes.paste(relief(couleur.crop((k * l, 0, (k + 1) * l, couleur.size[1]))), (k * l, 0))
    cartes.save(os.path.join(dossier, "anim", a["id"] + "_relief.png"))
    print("  %d images : %s" % (len(pngs), os.path.relpath(sortie, RACINE).replace(os.sep, "/")))


def animer(perso, ids, refaire, essai, appels_voulus=None):
    """Les animations d'un personnage, une par lot : le solde est lu avant chacune. La première image est base.png."""
    from PIL import Image
    f = fiche(perso)
    dossier = os.path.join(RACINE, "assets", "personnages", perso)
    chemin_base = os.path.join(dossier, "base.png")
    if not os.path.exists(chemin_base):
        raise Erreur("Pas de sprite de base pour « %s » : %s manque (le candidat choisi par Gautier)." % (perso, chemin_base))
    with open(chemin_base, "rb") as b:
        depart = {"type": "base64", "base64": base64.b64encode(b.read()).decode("ascii"), "format": "png"}
    connues = [a["id"] for a in f.get("animations", [])]
    for i in ids:
        if i not in connues:
            raise Erreur("« %s » n'est pas une animation de la fiche (%s)." % (i, ", ".join(connues)))
    os.makedirs(os.path.join(dossier, "anim"), exist_ok=True)
    for a in f.get("animations", []):
        if ids and a["id"] not in ids:
            continue
        sortie = os.path.join(dossier, "anim", a["id"] + ".png")
        if os.path.exists(sortie) and not refaire and a["id"] not in ids:
            print("« %s » existe déjà : rien à faire." % a["nom"])
            continue
        if a.get("methode") == "squelette":
            pngs = animer_par_squelette(perso, f, a, appels_voulus, essai)
            if pngs:
                ranger_animation(perso, f, a, finir_animation(a, pngs))
            continue
        corps = {"first_frame": depart, "action": a["action"], "frame_count": int(a["images"]), "no_background": True}
        if a.get("retour"):
            corps["last_frame"] = depart
        if a.get("enrichir"):
            corps["enhance_prompt"] = True  # PixelLab détaille le mouvement avant de dessiner (0,05 génération)
        prix = prix_animation(f["taille"], a["images"])
        if essai:
            montre = dict(corps, first_frame="<base.png>")
            if "last_frame" in montre:
                montre["last_frame"] = "<base.png>"
            print("« %s », %d générations, demande qui partirait : %s" % (a["nom"], prix, json.dumps(montre, ensure_ascii=False)))
            continue
        avant = verifier_solde("l'animation « %s »" % a["nom"], prix)
        r = appel("POST", "/animate-with-text-v3", corps)
        tache = r.get("background_job_id")
        if not tache:
            raise Erreur("Réponse inattendue : %s" % json.dumps(forme(r), ensure_ascii=False))
        print("Animation lancée (%s)." % tache)
        reponse = attendre(tache)
        pngs = images(reponse)
        if not pngs:
            raise Erreur("Aucune image dans la réponse : %s" % json.dumps(forme(reponse), ensure_ascii=False)[:800])
        couleur = bande(pngs, f["taille"])
        couleur.save(sortie)
        l = int(f["taille"][0])
        cartes = Image.new("RGBA", couleur.size, (128, 128, 255, 0))
        for k in range(len(pngs)):
            cartes.paste(relief(couleur.crop((k * l, 0, (k + 1) * l, couleur.size[1]))), (k * l, 0))
        cartes.save(os.path.join(dossier, "anim", a["id"] + "_relief.png"))
        apres = solde()
        print("  %d images : %s" % (len(pngs), os.path.relpath(sortie, RACINE).replace(os.sep, "/")))
        print("  Coût du lot : %s. Solde après : %s." % (cout(avant, apres), texte_solde(apres)))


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
    an = sous.add_parser("animer", help="les animations d'un personnage, à partir de base.png")
    an.add_argument("perso")
    an.add_argument("ids", nargs="*", help="les animations à faire (par défaut : celles qui manquent)")
    an.add_argument("--refaire", action="store_true", help="refaire aussi celles qui existent")
    an.add_argument("--essai", action="store_true", help="montrer les demandes sans rien dépenser")
    an.add_argument("--appel", action="append", default=[], help="pour une animation par squelette : ne refaire que cet appel")
    mo = sous.add_parser("monter", help="refaire les bandes d'images depuis la réserve (montage, visage), sans rien dépenser")
    mo.add_argument("perso")
    mo.add_argument("ids", nargs="+")
    sq = sous.add_parser("squelette", help="faire lire le squelette du sprite de base (1 génération)")
    sq.add_argument("perso")
    sq.add_argument("--refaire", action="store_true")
    a = p.parse_args()
    try:
        if a.commande == "solde":
            print("Solde : %s." % texte_solde(solde()))
        elif a.commande == "devis":
            devis(a.perso)
        elif a.commande == "animer":
            animer(a.perso, a.ids, a.refaire, a.essai, a.appel)
        elif a.commande == "monter":
            animer(a.perso, a.ids, True, False, [""])
        elif a.commande == "squelette":
            squelette(a.perso, a.refaire)
        elif a.commande == "sprite":
            sprite(a.perso, a.graine, a.essai)
    except Erreur as e:
        print("ARRÊT : %s" % e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
