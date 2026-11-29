# -*- coding: utf-8 -*-
"""Dessine la flèche de l'Archer (assets/personnages/archer/fleche.png), pixel par pixel : la même que celle que
PixelLab met sur la corde (le fût sombre, l'empennage rouge, la pointe dorée), 72 × 7 pixels, pointe à droite.
C'est elle qui vole quand il tire.

    python tools/fleche_archer.py
"""
import os
import sys

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LARGEUR, HAUTEUR = 72, 7

BOIS_CLAIR, BOIS, BOIS_SOMBRE = (122, 84, 58), (75, 57, 47), (33, 22, 28)
ROUGE_CLAIR, ROUGE, ROUGE_SOMBRE = (176, 58, 74), (130, 36, 55), (55, 7, 20)
OR_VIF, OR, OR_MOYEN, OR_SOMBRE = (255, 242, 192), (224, 195, 128), (189, 153, 96), (141, 106, 64)


def dessiner():
    image = Image.new("RGBA", (LARGEUR, HAUTEUR), (0, 0, 0, 0))
    px = image.load()

    def point(x, y, couleur):
        px[x, y] = couleur + (255,)

    # Le fût : deux pixels d'épaisseur, le dessus plus clair.
    for x in range(2, 63):
        point(x, 3, BOIS_CLAIR if 12 <= x else BOIS)
        point(x, 4, BOIS_SOMBRE)
    # L'encoche.
    point(0, 3, BOIS_SOMBRE)
    point(1, 3, BOIS)
    point(0, 4, BOIS_SOMBRE)
    point(1, 4, BOIS_SOMBRE)
    # L'empennage : deux plumes rouges, en biseau vers l'arrière.
    for x in range(2, 11):
        point(x, 2, ROUGE if x < 9 else ROUGE_SOMBRE)
        point(x, 5, ROUGE if x < 9 else ROUGE_SOMBRE)
    for x in range(1, 9):
        point(x, 1, ROUGE_CLAIR if x < 6 else ROUGE)
        point(x, 6, ROUGE_SOMBRE)
    for x in range(1, 6):
        point(x, 0, ROUGE)
    # La pointe : un fer de lance doré.
    for x in range(62, 66):
        point(x, 1, OR_SOMBRE)
        point(x, 5, OR_SOMBRE)
    for x in range(62, 69):
        point(x, 2, OR)
        point(x, 4, OR_MOYEN)
    for x in range(62, 72):
        point(x, 3, OR_VIF if x > 66 else OR)
    point(69, 4, OR_SOMBRE)
    point(66, 1, OR_SOMBRE)
    return image


def main():
    chemin = os.path.join(RACINE, "assets", "personnages", "archer", "fleche.png")
    dessiner().save(chemin)
    print(os.path.relpath(chemin, RACINE).replace(os.sep, "/"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
