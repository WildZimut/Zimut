# Sorts passifs (déc. 2026)

Passifs **communs à tous les héros**, choisis dans l'onglet **SORTS** de la fiche (bloc « Passifs »).

## Règles
- **3 emplacements**, ouverts aux niveaux **10, 15 et 20** du héros.
- Les 20 passifs sont disponibles dès qu'un emplacement est ouvert : on choisit, on ne débloque pas.
- Changement libre hors combat ; un passif n'occupe qu'un emplacement.
- Passifs **enregistrés dans chaque build** (et donc dans les équipes enregistrées).
- Bouton **CONSEILLÉS** : passifs proposés selon le style du build (`Passives.ADVICE`).
- L'IA et le mode Auto en profitent sans réglage : tout se déclenche dans le moteur de combat.

## Principe : pas de doublon avec l'existant
Voies, talents communs, bonus de style et équipement donnent des **bonus fixes**. Un passif n'est
**jamais** un bonus de stat permanent : il se déclenche dans une situation de combat, ou demande un
choix de jeu (ne pas bouger, garder des PA, garder des PM, se placer au contact ou loin…).

## Liste
| Passif | Catégorie | Effet |
|---|---|---|
| Ouverture | Attaque | +25 % de dégâts sur une cible qui a tous ses PV |
| Achèvement | Attaque | +20 % de dégâts sur une cible sous 30 % PV |
| Opportuniste | Attaque | +15 % de dégâts sur une cible ralentie, immobilisée ou étourdie |
| Ferveur | Attaque | Vaincre un ennemi rend 1 PA (une fois par tour) |
| Sniper | Attaque | +4 % de dégâts par case au-delà de 3 (max +16 %) |
| Bagarreur | Attaque | +15 % de dégâts sur une cible au contact |
| Venin tenace | Attaque | Poison, brûlure et saignement infligés : +1 tour |
| Dernier rempart | Défense | Sous 35 % PV : −20 % de dégâts subis |
| Seconde peau | Défense | Premier coup reçu à chaque tour de jeu : −30 % |
| Épines | Défense | Renvoie 15 % des dégâts reçus au corps à corps |
| Garde | Défense | Finir son tour sans bouger : −15 % de dégâts subis jusqu'à son prochain tour |
| Esprit clair | Défense | Altérations subies : −1 tour (au moins 1) |
| Sang-froid | Défense | Les critiques reçus ne font pas de dégâts en plus |
| Main secourable | Soutien | +20 % de soins sur un allié sous 40 % PV |
| Vampirisme | Soutien | Récupère 8 % des dégâts infligés par ses sorts |
| Bénédiction durable | Soutien | Bonus lancés sur un allié : +1 tour |
| Protecteur | Soutien | Alliés au contact : −10 % de dégâts subis |
| Pas cadencé | Tempo | +1 PM à chaque tour impair |
| Œil de lynx | Tempo | +1 de portée par PM encore disponible (max +2) |
| Concentration | Tempo | Finir son tour avec ≥ 2 PA : +10 % dégâts et soins au tour suivant |

## Code
- `scripts/Passives.gd` : liste, emplacements, conseils, règles de dégâts (`dealt_mult`, `taken_mult`, `range_bonus`).
- `Combat.calc_damage` : passifs de dégâts infligés / subis, Sang-froid.
- `GameManager` : début / fin de tour (Pas cadencé, Garde, Concentration), impacts (Seconde peau,
  Vampirisme, Épines), K.O. (Ferveur), durées (`_apply_status`), soins (`_heal_amount`), portée (Œil de lynx),
  Protecteur (`_refresh_board_markers`).
- Tests : `tests/test_passifs.gd` ; simulation : `tests/sim_passifs.gd`.

## Plus tard (contenu haut niveau)
Passifs propres à chaque classe, passifs des monstres et des boss.
