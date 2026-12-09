#!/usr/bin/env python3
"""Classes avancées (déc. 2026) — source unique du contenu, à la manière des seconds métiers de Rappelz.

Chaque voie (data/voies.txt) mène à DEUX classes avancées, débloquées au niveau 40 quand la voie
principale a atteint sa Maîtrise. Chaque classe avancée apporte :
  • 3 sorts exclusifs (niveaux 40, 55, 75) — écrits dans data/sorts.txt ;
  • un arbre de 5 rangs payés en points de voie — data/classes_avancees_rangs.txt ;
  • un renforcement de la spécialisation (rendements des caractéristiques) — data/classes_avancees.txt.
Les deux classes avancées d'une même voie penchent vers deux styles de jeu différents (data/styles.txt).

Usage : python3 tools/gen_classes_avancees.py   (idempotent : remplace les lignes qu'il a écrites)
Puis : python3 tools/gen_icon_variants.py (icônes uniques par classe).
"""
import csv, io, re, os

LEVELS = [40, 55, 75]
RANK_NAMES = [("Éveil", "Awakening"), ("Technique secrète", "Secret technique"), ("Discipline", "Discipline"),
              ("Technique ultime", "Ultimate technique"), ("Consécration", "Consecration")]
MAGIC = {"Mage", "Druide", "Invocateur", "Heal", "Géomancien"}

# Sort : (nom, nom anglais, PA, portée, effet FR, effet EN, type, icône de base)
# Classe avancée : id, nom, nom EN, icône, couleur, description FR, description EN, style, renfort, sorts, (bonus r1, r3, r5)
A = {
"Tank": {
  "rempart": [
    ("paladin", "Paladin", "Paladin", "✚", "#ffd77a", "Protège et soigne : la foi au service du mur.", "Protects and heals: faith serving the wall.",
     "protecteur", "wisdom:0.15|defense:0.1",
     [("Bouclier béni", "Blessed shield", 3, 3, "Restaure 60 PV et +20% défense (2 tours; allié)", "Restores 60 HP and +20% defense (2 turns; ally)", "Soin", "shield_holy"),
      ("Jugement du paladin", "Paladin's judgment", 3, 3, "85 dégâts magiques (ignore 30% défense) + -20% dégâts (1 tour)", "85 magic damage (ignores 30% defense) + -20% damage (1 turn)", "Attaque", "judgment"),
      ("Aura de dévotion", "Devotion aura", 3, 0, "+25% résistance et +15% dégâts pour l'équipe (2 tours)", "+25% resistance and +15% damage for the team (2 turns)", "Buff", "supreme_bless")],
     ("heal_pct=6", "def_pct=5|mres=4", "revive_pct=20|heal_pct=8")),
    ("sentinelle", "Sentinelle", "Sentinel", "✋", "#6fa8e8", "Tient la ligne : provoque, attire et ne cède jamais.", "Holds the line: taunts, pulls and never yields.",
     "provocateur", "vita:0.1|defense:0.1",
     [("Défi collectif", "Mass challenge", 3, 1, "30 dégâts à tous les ennemis adjacents + force l'ennemi à attaquer (1 tour)", "30 damage to all adjacent enemies + forces the enemy to attack (1 turn)", "Attaque", "taunt"),
      ("Mur vivant", "Living wall", 3, 0, "+40% défense et immunité aux effets négatifs (2 tours)", "+40% defense and immunity to negative effects (2 turns)", "Buff", "stone_skin"),
      ("Ancrage", "Anchor", 4, 4, "95 dégâts + attire de 2 cases + étourdit 1 tour (40%)", "95 damage + pulls 2 cells + stuns 1 turn (40%)", "Attaque", "whip")],
     ("def_pct=5", "pv_pct=5|mres=4", "def_pct=8|start_immune_neg=1")),
  ],
  "briseur": [
    ("berserker", "Berserker", "Berserker", "⚔", "#e8735a", "La rage pure : frapper, frapper encore.", "Pure rage: strike, strike again.",
     "colosse", "force:0.15|agility:0.05",
     [("Frénésie sanglante", "Bloody frenzy", 2, 0, "+35% dégâts et +2 PM (2 tours)", "+35% damage and +2 MP (2 turns)", "Buff", "fury"),
      ("Tourbillon d'acier", "Steel whirlwind", 4, 1, "80 dégâts à tous les ennemis adjacents + saignement (12 dégâts/tour; 2 tours)", "80 damage to all adjacent enemies + bleeding (12 damage/turn; 2 turns)", "Attaque", "slash"),
      ("Coup fatal", "Fatal blow", 4, 1, "150 dégâts + tue si <20% PV", "150 damage + kills if <20% HP", "Attaque", "final_blow")],
     ("phys_pct=5", "crit_pct=4|lifesteal=3", "dmg_pct=8|crit_pct=4")),
    ("fracasseur", "Fracasseur", "Crusher", "✸", "#d6a35c", "Brise les rangs : ralentit, désarme et projette.", "Breaks ranks: slows, disarms and throws back.",
     "provocateur", "force:0.1|vita:0.1",
     [("Onde de fracas", "Crushing wave", 3, 4, "60 dégâts en zone (3x3) + ralentit 1 pm (2 tours)", "60 area damage (3x3) + slows 1 MP (2 turns)", "Attaque", "earthquake"),
      ("Brise-armure", "Armor breaker", 3, 1, "90 dégâts (ignore 50% défense) + -20% dégâts (2 tours)", "90 damage (ignores 50% defense) + -20% damage (2 turns)", "Attaque", "crushing"),
      ("Charge du titan", "Titan charge", 4, 4, "110 dégâts + repousse de 3 cases + -20% dégâts (1 tour)", "110 damage + pushes back 3 cells + -20% damage (1 turn)", "Attaque", "colossus")],
     ("phys_pct=4|def_pct=3", "pv_pct=5", "dmg_pct=6|def_pct=6")),
  ],
},
"Assassin": {
  "lame": [
    ("duelliste", "Duelliste", "Duelist", "⚔", "#f2c94c", "L'art du duel : un adversaire, un coup parfait.", "The art of the duel: one foe, one perfect strike.",
     "executeur", "agility:0.15|force:0.05",
     [("Botte secrète", "Secret thrust", 3, 1, "70 dégâts (critique si dos tourné) + saignement (12 dégâts/tour; 2 tours)", "70 damage (critical if back turned) + bleeding (12 damage/turn; 2 turns)", "Attaque", "dagger_fatal"),
      ("Danse des lames", "Dance of blades", 3, 2, "75 dégâts (saute sur 3 ennemis)", "75 damage (jumps to 3 enemies)", "Attaque", "dagger_rain"),
      ("Coup de maître", "Master stroke", 4, 1, "140 dégâts + -1 PA (1 tour) (critique si dos tourné)", "140 damage + -1 AP (1 turn) (critical if back turned)", "Attaque", "assassinate")],
     ("crit_pct=4", "phys_pct=5", "crit_pct=6|dmg_pct=5")),
    ("shinobi", "Shinobi", "Shinobi", "☾", "#9b8cff", "Invisible et insaisissable : frappe et disparaît.", "Invisible and elusive: strikes and vanishes.",
     "ombre", "agility:0.1|wisdom:0.1",
     [("Voile d'ombre", "Shadow veil", 2, 0, "Invisible et +2 PM (2 tours)", "Invisible and +2 MP (2 turns)", "Buff", "invisible"),
      ("Shuriken", "Shuriken", 2, 5, "50 dégâts (2 cibles) + ralentit 1 pm (1 tour)", "50 damage (2 targets) + slows 1 MP (1 turn)", "Attaque", "dagger_throw"),
      ("Marque fatale", "Fatal mark", 1, 0, "Critique garanti et +1 PA (1 tour)", "Guaranteed critical and +1 AP (1 turn)", "Buff", "death_mark")],
     ("dmg_pct=4", "crit_pct=4|pv_pct=4", "pm=1|dmg_pct=5")),
  ],
  "venin": [
    ("alchimiste", "Alchimiste", "Alchemist", "⚗", "#7bd36b", "Fioles et acides : les poisons à grande échelle.", "Flasks and acids: poison on a large scale.",
     "empoisonneur", "wisdom:0.15|agility:0.05",
     [("Fiole toxique", "Toxic flask", 3, 4, "45 dégâts en zone (3x3) + poison (20 dégâts/tour; 3 tours)", "45 area damage (3x3) + poison (20 damage/turn; 3 turns)", "Attaque", "poison_mass"),
      ("Acide corrosif", "Corrosive acid", 3, 3, "60 dégâts (ignore 40% défense) + brûle (15 dégâts/tour; 2 tours)", "60 damage (ignores 40% defense) + burns (15 damage/turn; 2 turns)", "Attaque", "poison_drop"),
      ("Pandémie", "Pandemic", 4, 4, "40 dégâts/tour (3 tours) à tous les ennemis + ralentit 1 pm", "40 damage/turn (3 turns) to all enemies + slows 1 MP", "Debuff", "poison_mass_t2")],
     ("poison_pct=10", "phys_pct=4", "poison_pct=15|dmg_pct=5")),
    ("faucheur", "Faucheur", "Reaper", "☠", "#8a5ad6", "Paralyse puis achève : la mort lente et sûre.", "Paralyzes then finishes: slow and certain death.",
     "executeur", "agility:0.1|force:0.1",
     [("Lame paralysante", "Paralyzing blade", 3, 1, "55 dégâts + étourdit 1 tour (35%) [Combo poison : bonus 40%]", "55 damage + stuns 1 turn (35%) [Combo poison: bonus 40%]", "Attaque", "low_blow"),
      ("Toile mortelle", "Deadly web", 3, 4, "Immobilise l'ennemi (2 tours) + poison (25 dégâts/tour; 2 tours)", "Roots the enemy (2 turns) + poison (25 damage/turn; 2 turns)", "Debuff", "trap_poison"),
      ("Fauchage", "Reaping", 4, 1, "120 dégâts + -1 PA (1 tour) [Combo saignement : bonus 60%]", "120 damage + -1 AP (1 turn) [Combo bleeding: bonus 60%]", "Attaque", "eviscerate")],
     ("poison_pct=8", "crit_pct=4", "dmg_pct=6|lifesteal=4")),
  ],
},
"Chasseur": {
  "faucon": [
    ("sniper", "Sniper", "Sniper", "⌖", "#f0a442", "Un tir, une cible : la précision absolue.", "One shot, one target: absolute precision.",
     "tireur", "force:0.1|agility:0.1",
     [("Tir chargé", "Charged shot", 1, 0, "+30% dégâts et critique garanti (prochaine attaque)", "+30% damage and guaranteed critical (next attack)", "Buff", "arrow_t3"),
      ("Balle perforante", "Piercing bullet", 3, 7, "95 dégâts (ignore 50% défense) + ralentit 1 pm (1 tour)", "95 damage (ignores 50% defense) + slows 1 MP (1 turn)", "Attaque", "arrow_pierce"),
      ("Tir mortel", "Deadly shot", 4, 9, "150 dégâts + tue si <20% PV", "150 damage + kills if <20% HP", "Attaque", "arrow_pierce_t3")],
     ("crit_pct=4", "phys_pct=5", "po=1|crit_pct=5")),
    ("rodeur", "Rôdeur", "Ranger", "✸", "#e08a4a", "Pluie de flèches et tirs de barrage sur les groupes.", "Arrow rain and barrage fire on groups.",
     "mitrailleur", "force:0.1|wisdom:0.05",
     [("Salve", "Salvo", 3, 6, "40 dégâts (saute sur 3 ennemis)", "40 damage (jumps to 3 enemies)", "Attaque", "arrow"),
      ("Flèches incendiaires", "Fire arrows", 4, 6, "55 dégâts à tous les ennemis + brûle (10 dégâts/tour; 2 tours)", "55 damage to all enemies + burns (10 damage/turn; 2 turns)", "Attaque", "arrow_fire"),
      ("Déluge", "Deluge", 4, 7, "90 dégâts en zone (4x4) + ralentit 1 pm (1 tour)", "90 area damage (4x4) + slows 1 MP (1 turn)", "Attaque", "arrow_explosive")],
     ("phys_pct=4", "dmg_pct=4", "dmg_pct=8")),
  ],
  "trappeur": [
    ("piegeur", "Maître-piégeur", "Trap master", "☯", "#8fc96a", "Le terrain est son arme : pièges et glyphes partout.", "The ground is his weapon: traps and glyphs everywhere.",
     "pisteur", "wisdom:0.15|defense:0.05",
     [("Piège à mâchoires", "Jaw trap", 2, 4, "Pose un piège : 60 dégâts + immobilise", "Sets a trap: 60 damage + roots", "Attaque", "trap"),
      ("Collet empoisonné", "Poisoned snare", 2, 4, "Pose un piège : 40 dégâts + poison (20 dégâts/tour; 3 tours)", "Sets a trap: 40 damage + poison (20 damage/turn; 3 turns)", "Attaque", "trap_poison"),
      ("Glyphe de capture", "Capture glyph", 3, 5, "Trace un glyphe (3x3; 3 tours) : ennemis 45 dégâts + immobilisés", "Draws a glyph (3x3; 3 turns): enemies take 45 damage + rooted", "Buff", "glyph_snare")],
     ("dmg_pct=4", "poison_pct=10", "dmg_pct=6|pm=1")),
    ("traqueur", "Traqueur", "Stalker", "➶", "#c9b56a", "Attire, affaiblit et cloue sa proie au sol.", "Pulls, weakens and pins down his prey.",
     "tireur", "force:0.1|wisdom:0.1",
     [("Lasso renforcé", "Reinforced lasso", 2, 5, "50 dégâts + attire de 3 cases + ralentit 1 pm (1 tour)", "50 damage + pulls 3 cells + slows 1 MP (1 turn)", "Attaque", "whip"),
      ("Flèche de traque", "Tracking arrow", 3, 7, "70 dégâts + -20% dégâts (2 tours) (critique si dos tourné)", "70 damage + -20% damage (2 turns) (critical if back turned)", "Attaque", "arrow_holy"),
      ("Filet d'acier", "Steel net", 4, 5, "60 dégâts en zone (3x3) + immobilise (1 tour)", "60 area damage (3x3) + roots (1 turn)", "Attaque", "trap_para")],
     ("phys_pct=4", "crit_pct=4", "dmg_pct=6|crit_pct=4")),
  ],
},
"Mage": {
  "pyro": [
    ("archimage", "Archimage", "Archmage", "✦", "#ff7a45", "La puissance brute des arcanes en zone.", "The raw power of arcana, in areas.",
     "destructeur", "intelligence:0.15|agility:0.05",
     [("Météore", "Meteor", 4, 6, "70 dégâts magiques en zone (3x3) + étourdit 1 tour (25%)", "70 magic area damage (3x3) + stuns 1 turn (25%)", "Attaque", "meteor"),
      ("Nova arcanique", "Arcane nova", 3, 1, "80 dégâts magiques à tous les ennemis adjacents + repousse de 1 case", "80 magic damage to all adjacent enemies + pushes back 1 cell", "Attaque", "explosion"),
      ("Apocalypse ardente", "Burning apocalypse", 4, 6, "120 dégâts magiques en zone (4x4) + brûle (15 dégâts/tour; 2 tours)", "120 magic area damage (4x4) + burns (15 damage/turn; 2 turns)", "Attaque", "apocalypse")],
     ("mag_pct=5", "crit_pct=4", "mag_pct=8|dmg_pct=4")),
    ("demoniste", "Démoniste", "Warlock", "☄", "#c74b6b", "Malédictions et pactes : brûler l'ennemi à petit feu.", "Curses and pacts: burn the enemy slowly.",
     "incendiaire", "intelligence:0.1|wisdom:0.1",
     [("Malédiction ardente", "Burning curse", 3, 5, "50 dégâts magiques + brûle (15 dégâts/tour; 3 tours) + -1 PA (1 tour)", "50 magic damage + burns (15 damage/turn; 3 turns) + -1 AP (1 turn)", "Attaque", "curse"),
      ("Pacte infernal", "Infernal pact", 2, 0, "+40% dégâts et +1 PA (2 tours)", "+40% damage and +1 AP (2 turns)", "Buff", "fire_breath"),
      ("Siphon d'âme", "Soul siphon", 4, 5, "110 dégâts magiques (2 cibles) [Combo brûlure : bonus 40%]", "110 magic damage (2 targets) [Combo burn: bonus 40%]", "Attaque", "curse_t2")],
     ("mag_pct=4", "lifesteal=4", "dmg_pct=8")),
  ],
  "givre": [
    ("seigneur_hiver", "Seigneur de l'hiver", "Winter lord", "❄", "#7fc8ff", "Le froid qui fige : immobiliser puis briser.", "The freezing cold: root, then shatter.",
     "glacial", "wisdom:0.15|intelligence:0.05",
     [("Prison de glace", "Ice prison", 3, 5, "Immobilise l'ennemi (2 tours) + -20% dégâts (2 tours)", "Roots the enemy (2 turns) + -20% damage (2 turns)", "Debuff", "freeze"),
      ("Blizzard", "Blizzard", 4, 5, "60 dégâts magiques à tous les ennemis + ralentit 1 pm (2 tours)", "60 magic damage to all enemies + slows 1 MP (2 turns)", "Attaque", "freeze"),
      ("Zéro absolu", "Absolute zero", 4, 5, "130 dégâts magiques + étourdit 1 tour (50%) [Combo ralentissement : bonus 40%]", "130 magic damage + stuns 1 turn (50%) [Combo slow: bonus 40%]", "Attaque", "freeze")],
     ("def_pct=5", "mres=6", "mag_pct=6|def_pct=6")),
    ("chronomancien", "Chronomancien", "Chronomancer", "⧗", "#b4a0ff", "Maître du temps : donne des tours aux alliés, en vole aux ennemis.", "Master of time: gives turns to allies, steals them from foes.",
     "glacial", "intelligence:0.1|wisdom:0.1",
     [("Accélération", "Acceleration", 2, 4, "+2 PM et +1 PA pour 2 tours (allié)", "+2 MP and +1 AP for 2 turns (ally)", "Buff", "haste"),
      ("Distorsion", "Distortion", 3, 5, "60 dégâts magiques + -2 PA (1 tour)", "60 magic damage + -2 AP (1 turn)", "Attaque", "regression"),
      ("Arrêt du temps", "Time stop", 3, 4, "Immunité à tous les dégâts (1 tour; allié)", "Immunity to all damage (1 turn; ally)", "Buff", "arcane_shield")],
     ("mag_pct=4", "pv_pct=5", "pa=1|mres=5")),
  ],
},
"Druide": {
  "aube": [
    ("hierophante", "Hiérophante", "Hierophant", "❤", "#ffd77a", "Le grand guérisseur : soigne tout le groupe à la fois.", "The great healer: heals the whole group at once.",
     "guerisseur", "wisdom:0.15|vita:0.05",
     [("Floraison sacrée", "Sacred bloom", 4, 0, "Restaure 25% PV à tous les alliés", "Restores 25% HP to all allies", "Soin", "heal_group"),
      ("Rosée de l'aube", "Dawn dew", 3, 3, "Soigne 25 PV/tour pendant 3 tours et +20% défense (3 tours; allié)", "Heals 25 HP/turn for 3 turns and +20% defense (3 turns; ally)", "Soin", "heal_leaf"),
      ("Renouveau", "Renewal", 4, 3, "Restaure 120 PV + 30 dégâts aux ennemis adjacents", "Restores 120 HP + 30 damage to adjacent enemies", "Soin", "rebirth")],
     ("heal_pct=6", "mres=5", "heal_pct=10|revive_pct=20")),
    ("oracle", "Oracle", "Oracle", "✶", "#ffb86b", "Voit l'issue du combat : renforce l'équipe entière.", "Sees the battle's outcome: empowers the whole team.",
     "inspirateur", "wisdom:0.1|intelligence:0.1",
     [("Hymne de guerre", "War hymn", 3, 0, "+20% dégâts et +1 PM pour l'équipe (2 tours)", "+20% damage and +1 MP for the team (2 turns)", "Buff", "inspire"),
      ("Don de vitalité", "Gift of vitality", 2, 3, "+2 PA et +25% défense pour 2 tours (allié)", "+2 AP and +25% defense for 2 turns (ally)", "Buff", "bless"),
      ("Prophétie", "Prophecy", 4, 0, "+1 PA et +25% résistance pour l'équipe (2 tours)", "+1 AP and +25% resistance for the team (2 turns)", "Buff", "supreme_bless_t3")],
     ("heal_pct=5", "def_pct=5", "bless_def=10|heal_pct=6")),
  ],
  "courroux": [
    ("chaman", "Chaman", "Shaman", "⚡", "#c76bd9", "La tempête de la nature : foudre, épines et racines.", "Nature's storm: lightning, thorns and roots.",
     "courroux", "intelligence:0.15|force:0.05",
     [("Tempête d'épines", "Thorn storm", 3, 4, "45 dégâts magiques en zone (3x3) + poison (15 dégâts/tour; 2 tours)", "45 magic area damage (3x3) + poison (15 damage/turn; 2 turns)", "Attaque", "thorn_multi"),
      ("Foudre sauvage", "Wild lightning", 3, 5, "90 dégâts magiques (saute sur 2 ennemis) + ralentit 1 pm (1 tour)", "90 magic damage (jumps to 2 enemies) + slows 1 MP (1 turn)", "Attaque", "lightning"),
      ("Courroux de Gaïa", "Gaia's fury", 4, 4, "130 dégâts magiques à tous les ennemis + immobilise (1 tour)", "130 magic damage to all enemies + roots (1 turn)", "Attaque", "nature_wrath")],
     ("mag_pct=5", "poison_pct=10", "mag_pct=8")),
    ("metamorphe", "Métamorphe", "Shapeshifter", "☘", "#9a7b4f", "Prend la forme de l'ours : encaisse et déchire au corps à corps.", "Takes the bear's shape: tanks and tears in melee.",
     "courroux", "force:0.15|vita:0.1",
     [("Forme d'ours", "Bear form", 2, 0, "+30% défense et +20% dégâts (3 tours)", "+30% defense and +20% damage (3 turns)", "Buff", "roar"),
      ("Griffes sauvages", "Wild claws", 3, 1, "85 dégâts + saignement (15 dégâts/tour; 2 tours)", "85 damage + bleeding (15 damage/turn; 2 turns)", "Attaque", "claw"),
      ("Rugissement", "Roar", 4, 1, "70 dégâts à tous les ennemis adjacents + étourdit 1 tour (30%)", "70 damage to all adjacent enemies + stuns 1 turn (30%)", "Attaque", "forest_roar")],
     ("pv_pct=5", "def_pct=5|lifesteal=3", "dmg_pct=6|pv_pct=6")),
  ],
},
"Heal": {
  "sanctuaire": [
    ("pretre", "Grand prêtre", "High priest", "❤", "#9ee6a0", "Le soin à son sommet : personne ne tombe.", "Healing at its peak: nobody falls.",
     "soigneur", "wisdom:0.15|intelligence:0.05",
     [("Prière de guérison", "Healing prayer", 4, 0, "Soigne 20 PV/tour pendant 3 tours à tous les alliés et +15% défense (3 tours)", "Heals 20 HP/turn for 3 turns to all allies and +15% defense (3 turns)", "Soin", "heal_group_t2"),
      ("Main de lumière", "Hand of light", 3, 3, "Restaure 40% PV + supprime les effets négatifs", "Restores 40% HP + removes negative effects", "Soin", "heal_hand_t2"),
      ("Rayonnement", "Radiance", 4, 0, "Restaure 90 PV à tous les alliés + 25 dégâts aux ennemis adjacents", "Restores 90 HP to all allies + 25 damage to adjacent enemies", "Soin", "light_burst")],
     ("heal_pct=6", "pv_pct=5", "heal_pct=10|revive_pct=20")),
    ("bastion", "Bastion de lumière", "Light bastion", "⛨", "#ffe9a0", "Boucliers et immunités : l'équipe devient intouchable.", "Shields and immunities: the team becomes untouchable.",
     "gardien", "wisdom:0.1|vita:0.1",
     [("Égide divine", "Divine aegis", 3, 3, "+30% défense et immunité aux effets négatifs (2 tours; allié)", "+30% defense and immunity to negative effects (2 turns; ally)", "Buff", "shield_holy"),
      ("Dôme de lumière", "Light dome", 4, 0, "+20% résistance et +10% esquive pour l'équipe (2 tours)", "+20% resistance and +10% dodge for the team (2 turns)", "Buff", "shield_holy_t2"),
      ("Sacrifice", "Sacrifice", 4, 3, "Restaure 150 PV et immunité (1 tour; allié)", "Restores 150 HP and immunity (1 turn; ally)", "Soin", "shield_holy_t3")],
     ("def_pct=5", "mres=6", "def_pct=8|heal_pct=6")),
  ],
  "inquisiteur": [
    ("exorciste", "Exorciste", "Exorcist", "✦", "#ffe36b", "La lumière qui brûle : purifie les groupes ennemis par le feu.", "The burning light: purges enemy groups with fire.",
     "inquisiteur", "intelligence:0.15|wisdom:0.05",
     [("Bûcher sacré", "Sacred pyre", 4, 5, "60 dégâts magiques à tous les ennemis + brûle (12 dégâts/tour; 2 tours)", "60 magic damage to all enemies + burns (12 damage/turn; 2 turns)", "Attaque", "glyph_flame"),
      ("Sentence divine", "Divine sentence", 4, 5, "120 dégâts magiques (<30% pv)", "120 magic damage (<30% hp)", "Attaque", "judgment_t2"),
      ("Lumière aveuglante", "Blinding light", 4, 5, "90 dégâts magiques en zone (3x3) + étourdit 1 tour (35%)", "90 magic area damage (3x3) + stuns 1 turn (35%)", "Attaque", "light")],
     ("mag_pct=5", "crit_pct=4", "mag_pct=8|dmg_pct=4")),
    ("croise", "Croisé", "Crusader", "⚔", "#f5c46b", "Combat au premier rang, protégé par sa foi.", "Fights in the front line, shielded by faith.",
     "inquisiteur", "intelligence:0.1|vita:0.1",
     [("Marteau de foi", "Hammer of faith", 3, 2, "75 dégâts magiques + -1 PA (1 tour)", "75 magic damage + -1 AP (1 turn)", "Attaque", "holy_attack_t2"),
      ("Ferveur du croisé", "Crusader's fervor", 2, 0, "+30% dégâts et +20% défense (2 tours)", "+30% damage and +20% defense (2 turns)", "Buff", "divine_t2"),
      ("Châtiment final", "Final punishment", 4, 3, "150 dégâts magiques + tue si <20% PV", "150 magic damage + kills if <20% HP", "Attaque", "holy_attack_t3")],
     ("def_pct=4|mag_pct=3", "pv_pct=5", "dmg_pct=6|lifesteal=4")),
  ],
},
"Invocateur": {
  "meute": [
    ("chimeriste", "Maître des chimères", "Chimera master", "♣", "#b58cff", "Ses familiers deviennent des bêtes de guerre.", "His familiars become beasts of war.",
     "meute", "intelligence:0.1|vita:0.1",
     [("Sauvagerie", "Savagery", 2, 1, "L'invocation gagne +30% dégâts et +2 PM (2 tours)", "The summon gains +30% damage and +2 MP (2 turns)", "Buff", "howl"),
      ("Carapace", "Carapace", 2, 1, "L'invocation gagne +40% défense et immunité aux effets négatifs (2 tours)", "The summon gains +40% defense and immunity to negative effects (2 turns)", "Buff", "shell"),
      ("Assaut de la meute", "Pack assault", 3, 5, "L'invocation attaque (dégâts = 40 + niveau/2) + saignement (15 dégâts/tour; 2 tours)", "The summon attacks (damage = 40 + level/2) + bleeding (15 damage/turn; 2 turns)", "Attaque", "bite")],
     ("summon_pct=8", "summon_pct=10", "summon_pct=15|pv_pct=5")),
    ("necromancien", "Nécromancien", "Necromancer", "☠", "#7d6bb5", "Draine la vie des ennemis et la rend à l'équipe par ses familiers.", "Drains enemies' life and returns it to the team through his familiars.",
     "lien", "intelligence:0.1|wisdom:0.1",
     [("Moisson d'âmes", "Soul harvest", 3, 1, "L'invocation restaure 30 PV à tous les alliés et +1 PM (2 tours)", "The summon restores 30 HP to all allies and +1 MP (2 turns)", "Soin", "heal_shadow"),
      ("Peste noire", "Black plague", 3, 5, "65 dégâts magiques + poison (15 dégâts/tour; 3 tours)", "65 magic damage + poison (15 damage/turn; 3 turns)", "Attaque", "bone"),
      ("Sceau de la mort", "Death seal", 4, 5, "100 dégâts magiques + -2 PA (1 tour)", "100 magic damage + -2 AP (1 turn)", "Attaque", "death_mark")],
     ("heal_pct=6", "lifesteal=4", "summon_pct=10|heal_pct=6")),
  ],
  "spirite": [
    ("medium", "Médium", "Medium", "✦", "#6be3d9", "Canalise les esprits : sorts de zone et entraves.", "Channels spirits: area spells and bindings.",
     "spirite", "intelligence:0.15|agility:0.05",
     [("Possession", "Possession", 3, 5, "70 dégâts magiques + immobilise (1 tour)", "70 magic damage + roots (1 turn)", "Attaque", "spectral"),
      ("Vague spectrale", "Spectral wave", 4, 5, "70 dégâts magiques en zone (3x3) + -20% dégâts (1 tour)", "70 magic area damage (3x3) + -20% damage (1 turn)", "Attaque", "spectral_bolt"),
      ("Tempête d'âmes", "Soul storm", 4, 5, "100 dégâts magiques à tous les ennemis + étourdit 1 tour (25%)", "100 magic damage to all enemies + stuns 1 turn (25%)", "Attaque", "glyph_shadow")],
     ("mag_pct=5", "crit_pct=4", "mag_pct=8")),
    ("spectre", "Spectre", "Wraith", "☾", "#5fa0c8", "À moitié dans l'au-delà : intouchable et glacial.", "Half in the beyond: untouchable and icy.",
     "spirite", "intelligence:0.1|agility:0.1",
     [("Pas spectral", "Spectral step", 1, 0, "Invisible et +30% esquive (2 tours)", "Invisible and +30% dodge (2 turns)", "Buff", "invis_magic"),
      ("Toucher glacé", "Icy touch", 3, 3, "80 dégâts magiques (ignore 40% défense) + ralentit 1 pm (1 tour)", "80 magic damage (ignores 40% defense) + slows 1 MP (1 turn)", "Attaque", "freeze"),
      ("Forme spectrale", "Spectral form", 3, 0, "Immunité aux dégâts physiques et +1 PA (2 tours)", "Immunity to physical damage and +1 AP (2 turns)", "Buff", "invis_total_t2")],
     ("mag_pct=4", "pv_pct=5", "dmg_pct=6|pm=1")),
  ],
},
"Sylvain": {
  "gardien": [
    ("ancien", "Gardien ancestral", "Ancestral warden", "❤", "#86d36b", "La forêt protège les siens : soins et écorce pour tous.", "The forest protects its own: heals and bark for everyone.",
     "gardien", "wisdom:0.15|vita:0.05",
     [("Bénédiction de la sève", "Sap blessing", 3, 3, "Restaure 60 PV et +25% défense (2 tours; allié)", "Restores 60 HP and +25% defense (2 turns; ally)", "Soin", "sap"),
      ("Racines protectrices", "Protective roots", 3, 0, "+30% résistance pour l'équipe (2 tours)", "+30% resistance for the team (2 turns)", "Buff", "shield_roots"),
      ("Cœur de chêne", "Oak heart", 4, 0, "Restaure 25% PV à tous les alliés + supprime les effets négatifs", "Restores 25% HP to all allies + removes negative effects", "Soin", "heal_nature")],
     ("heal_pct=6", "def_pct=5", "heal_pct=10|def_pct=5")),
    ("esprit_bois", "Esprit des bois", "Woodland spirit", "♣", "#5bbf7a", "Fait pousser la forêt sur le champ de bataille.", "Grows the forest on the battlefield.",
     "sylve", "wisdom:0.1|intelligence:0.1",
     [("Bosquet", "Grove", 3, 4, "Trace un glyphe (3x3; 3 tours) : alliés soigne 15 | ennemis immobilisés", "Draws a glyph (3x3; 3 turns): allies heal 15 | enemies rooted", "Buff", "roots_block"),
      ("Lianes étrangleuses", "Strangling vines", 3, 4, "60 dégâts magiques en zone (3x3) + immobilise (1 tour)", "60 magic area damage (3x3) + roots (1 turn)", "Attaque", "ivy"),
      ("Colère des anciens", "Wrath of the elders", 2, 1, "L'invocation gagne +40% dégâts et +30% défense (2 tours)", "The summon gains +40% damage and +30% defense (2 turns)", "Buff", "wood_arm")],
     ("summon_pct=8", "mag_pct=4", "summon_pct=15|mag_pct=4")),
  ],
  "ronces": [
    ("rose_noire", "Rose noire", "Black rose", "✿", "#c94f7c", "Beauté vénéneuse : poisons et saignements à profusion.", "Venomous beauty: poisons and bleeding galore.",
     "ronces", "intelligence:0.15|wisdom:0.05",
     [("Épines vénéneuses", "Venomous thorns", 4, 4, "40 dégâts magiques à tous les ennemis + poison (15 dégâts/tour; 3 tours)", "40 magic damage to all enemies + poison (15 damage/turn; 3 turns)", "Attaque", "thorn"),
      ("Saignée florale", "Floral bleed", 3, 4, "70 dégâts magiques + saignement (20 dégâts/tour; 2 tours)", "70 magic damage + bleeding (20 damage/turn; 2 turns)", "Attaque", "petal_storm"),
      ("Jardin mortel", "Deadly garden", 4, 5, "Trace un glyphe (3x3; 3 tours) : ennemis 40 dégâts + poison (20 dégâts/tour; 2 tours)", "Draws a glyph (3x3; 3 turns): enemies take 40 damage + poison (20 damage/turn; 2 turns)", "Buff", "glyph_venom")],
     ("poison_pct=10", "mag_pct=4", "poison_pct=15|mag_pct=5")),
    ("mycologue", "Mycologue", "Mycologist", "⚘", "#b79a5a", "Spores et champignons : endort, empoisonne et piège.", "Spores and mushrooms: puts to sleep, poisons and traps.",
     "ronces", "intelligence:0.1|wisdom:0.1",
     [("Spores soporifiques", "Sleeping spores", 3, 4, "40 dégâts magiques en zone (3x3) + étourdit 1 tour (30%)", "40 magic area damage (3x3) + stuns 1 turn (30%)", "Attaque", "spores"),
      ("Champignon explosif", "Exploding mushroom", 2, 4, "Pose un piège : 70 dégâts + poison (15 dégâts/tour; 2 tours)", "Sets a trap: 70 damage + poison (15 damage/turn; 2 turns)", "Attaque", "thorn_trap"),
      ("Nuage pourrissant", "Rotting cloud", 4, 5, "90 dégâts magiques en zone (3x3) + -20% dégâts (2 tours)", "90 magic area damage (3x3) + -20% damage (2 turns)", "Attaque", "poison_mass")],
     ("mag_pct=4", "poison_pct=10", "dmg_pct=6|poison_pct=10")),
  ],
},
"Géomancien": {
  "batisseur": [
    ("runiste", "Forgeron runique", "Rune smith", "⛨", "#d6a35c", "Grave des runes protectrices dans la pierre.", "Carves protective runes in stone.",
     "batisseur", "defense:0.15|vita:0.05",
     [("Rune de pierre", "Stone rune", 3, 4, "Trace un glyphe (3x3; 3 tours) : alliés +25% défense et soigne 10", "Draws a glyph (3x3; 3 turns): allies +25% defense and heal 10", "Buff", "glyph_stone"),
      ("Peau de diamant", "Diamond skin", 2, 0, "Immunité aux dégâts physiques et +20% dégâts (1 tour)", "Immunity to physical damage and +20% damage (1 turn)", "Buff", "stone_skin"),
      ("Forteresse de pierre", "Stone fortress", 4, 0, "+40% résistance pour l'équipe (2 tours)", "+40% resistance for the team (2 turns)", "Buff", "wall")],
     ("def_pct=5", "summon_pct=10", "def_pct=8|mech_pct=10")),
    ("gemmologue", "Gemmologue", "Gemologist", "◆", "#b0e0ff", "Le cristal emprisonne : cages, éclats et pétrification.", "Crystal imprisons: cages, shards and petrification.",
     "geolier", "intelligence:0.1|defense:0.1",
     [("Cage de cristal", "Crystal cage", 3, 5, "Immobilise l'ennemi (2 tours) + -20% dégâts (1 tour)", "Roots the enemy (2 turns) + -20% damage (1 turn)", "Debuff", "crystal_lance"),
      ("Éclats de quartz", "Quartz shards", 3, 5, "55 dégâts magiques (saute sur 3 ennemis) + ralentit 1 pm (1 tour)", "55 magic damage (jumps to 3 enemies) + slows 1 MP (1 turn)", "Attaque", "sandstone"),
      ("Pétrification", "Petrification", 4, 5, "90 dégâts magiques + étourdit 1 tour (60%)", "90 magic damage + stuns 1 turn (60%)", "Attaque", "stone_rage")],
     ("mag_pct=4", "def_pct=5", "mag_pct=6|dmg_pct=4")),
  ],
  "sismique": [
    ("tellurgiste", "Tellurgiste", "Tellurgist", "✸", "#e0884a", "Réveille la terre : failles, magma et cataclysmes.", "Wakes the earth: rifts, magma and cataclysms.",
     "seisme", "intelligence:0.15|wisdom:0.05",
     [("Faille sismique", "Seismic rift", 3, 5, "60 dégâts magiques en zone (3x3) + repousse de 1 case", "60 magic area damage (3x3) + pushes back 1 cell", "Attaque", "glyph_quake"),
      ("Magma", "Magma", 4, 5, "80 dégâts magiques à tous les ennemis + brûle (12 dégâts/tour; 2 tours)", "80 magic damage to all enemies + burns (12 damage/turn; 2 turns)", "Attaque", "amber_rain"),
      ("Cataclysme tellurique", "Telluric cataclysm", 4, 5, "130 dégâts magiques en zone (4x4) + étourdit 1 tour (30%)", "130 magic area damage (4x4) + stuns 1 turn (30%)", "Attaque", "cataclysm")],
     ("mag_pct=5", "crit_pct=4", "mag_pct=8|dmg_pct=4")),
    ("seigneur_dunes", "Seigneur des dunes", "Dune lord", "☼", "#e8c46b", "Le sable avale tout : enlise, aveugle et engloutit.", "Sand swallows everything: bogs down, blinds and engulfs.",
     "geolier", "intelligence:0.1|wisdom:0.1",
     [("Sables mouvants", "Quicksand", 3, 5, "Trace un glyphe (3x3; 3 tours) : ennemis ralentis 2 pm + -20% dégâts", "Draws a glyph (3x3; 3 turns): enemies slowed by 2 MP + -20% damage", "Buff", "sandstorm"),
      ("Tourbillon de sable", "Sand whirl", 4, 5, "50 dégâts magiques à tous les ennemis + -20% dégâts (1 tour)", "50 magic damage to all enemies + -20% damage (1 turn)", "Attaque", "sandstorm"),
      ("Engloutissement", "Engulfing", 4, 5, "120 dégâts magiques + attire de 2 cases + immobilise (1 tour)", "120 magic damage + pulls 2 cells + roots (1 turn)", "Attaque", "rockslide")],
     ("mag_pct=4", "def_pct=5", "dmg_pct=6|pm=1")),
  ],
},
"Artificier": {
  "demolisseur": [
    ("artilleur", "Artilleur", "Gunner", "✸", "#ff8a3d", "Obus et frappes lourdes sur les groupes.", "Shells and heavy strikes on groups.",
     "demolisseur", "force:0.15|wisdom:0.05",
     [("Obus incendiaire", "Incendiary shell", 4, 6, "70 dégâts en zone (3x3) + brûle (12 dégâts/tour; 2 tours)", "70 area damage (3x3) + burns (12 damage/turn; 2 turns)", "Attaque", "explosion"),
      ("Mine paralysante", "Paralyzing mine", 3, 4, "Pose un piège (mine) : 90 dégâts + immobilise; explose en croix si on la déclenche", "Sets a trap (mine): 90 damage + roots; explodes in a cross if triggered", "Attaque", "ing_mine"),
      ("Frappe orbitale", "Orbital strike", 4, 8, "160 dégâts en zone (3x3) (ignore 30% défense)", "160 area damage (3x3) (ignores 30% defense)", "Attaque", "meteor_rain")],
     ("mech_pct=10", "phys_pct=4", "mech_pct=15|dmg_pct=5")),
    ("saboteur", "Saboteur", "Saboteur", "➶", "#c9a0a0", "Fumée, chevrotine et IEM : désorganise l'ennemi.", "Smoke, buckshot and EMP: disrupts the enemy.",
     "flingueur", "force:0.1|agility:0.1",
     [("Grenade fumigène", "Smoke grenade", 3, 5, "40 dégâts en zone (3x3) + -20% dégâts (2 tours)", "40 area damage (3x3) + -20% damage (2 turns)", "Attaque", "ing_bombe_assourd"),
      ("Chevrotine", "Buckshot", 3, 1, "70 dégâts à tous les ennemis adjacents + repousse de 2 cases", "70 damage to all adjacent enemies + pushes back 2 cells", "Attaque", "recoil"),
      ("Balle IEM", "EMP bullet", 4, 6, "100 dégâts + -2 PA (1 tour)", "100 damage + -2 AP (1 turn)", "Attaque", "lightning2")],
     ("phys_pct=4", "crit_pct=4", "dmg_pct=6|crit_pct=4")),
  ],
  "mecanicien": [
    ("ingenieur_siege", "Ingénieur de siège", "Siege engineer", "⚙", "#8fb4d6", "Tourelles surpuissantes et blindage réactif.", "Overpowered turrets and reactive plating.",
     "mecanicien", "defense:0.1|force:0.1",
     [("Surchauffe", "Overheat", 2, 4, "L'invocation gagne +40% dégâts et +20% défense (2 tours)", "The summon gains +40% damage and +20% defense (2 turns)", "Buff", "ing_tourelle"),
      ("Blindage réactif", "Reactive plating", 2, 0, "+35% défense et +20% résistance magie (2 tours)", "+35% defense and +20% magic resistance (2 turns)", "Buff", "armor"),
      ("Réparation d'urgence", "Emergency repair", 3, 3, "Restaure 30% PV + supprime les effets négatifs", "Restores 30% HP + removes negative effects", "Soin", "ing_maintenance")],
     ("summon_pct=8", "mech_pct=10", "summon_pct=15|mech_pct=10")),
    ("tacticien", "Tacticien", "Tactician", "✶", "#a6d6a0", "Drones et matériel pour toute l'équipe.", "Drones and gear for the whole team.",
     "mecanicien", "defense:0.1|wisdom:0.1",
     [("Drone soigneur", "Healing drone", 3, 0, "Soigne 20 PV/tour pendant 3 tours à tous les alliés", "Heals 20 HP/turn for 3 turns to all allies", "Soin", "ing_couplage"),
      ("Kit de survie", "Survival kit", 2, 3, "Restaure 70 PV et +20% défense (2 tours; allié)", "Restores 70 HP and +20% defense (2 turns; ally)", "Soin", "tank_heal"),
      ("Surcharge d'équipe", "Team overcharge", 4, 0, "+1 PA et +20% dégâts pour l'équipe (1 tour)", "+1 AP and +20% damage for the team (1 turn)", "Buff", "ing_detonateur")],
     ("heal_pct=6", "def_pct=5", "heal_pct=8|bless_def=8")),
  ],
},
}

GEN_MARK = "classes_avancees"


def num(t, rx):
    m = re.search(rx, t)
    return int(m.group(1)) if m else 0


def spell_row(classe, sp, level):
    name, _en, pa, po, eff, _effen, typ, _icon = sp
    magic = classe in MAGIC or "magiques" in eff
    dmg = num(eff, r"(\d+) dégâts(?!/)")
    heal = num(eff, r"[Rr]estaure (\d+) PV")
    phys, mag = (0, dmg) if magic else (dmg, 0)
    if typ in ("Soin", "Buff", "Debuff"):
        phys = mag = 0
    return [classe, name, str(pa), "0", str(po), eff, str(level), typ, str(phys), str(mag), str(heal), "0", "0", "0", "0", "0", "0"]


def tpl(s):
    return re.sub(r"\d+", "%d", s.replace("%", "%%"))


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(root)
    # ── sorts.txt : on retire les lignes déjà générées puis on ajoute
    all_names = set()
    for cl in A.values():
        for advs in cl.values():
            for adv in advs:
                for sp in adv[9]:
                    all_names.add(sp[0])
    lines = open("data/sorts.txt", encoding="utf-8").read().rstrip("\n").split("\n")
    keep = [l for l in lines if not (len(l.split(",")) > 2 and l.split(",")[1] in all_names)]
    existing = {l.split(",")[1] for l in keep[1:] if "," in l}
    clash = all_names & existing
    assert not clash, "noms déjà pris : %s" % clash
    for classe, voies in A.items():
        for voie, advs in voies.items():
            for adv in advs:
                for k, sp in enumerate(adv[9]):
                    assert "," not in sp[4], sp[4]
                    keep.append(",".join(spell_row(classe, sp, LEVELS[k])))
    open("data/sorts.txt", "w", encoding="utf-8").write("\n".join(keep) + "\n")
    # ── classes_avancees.txt
    out = io.StringIO()
    w = csv.writer(out, lineterminator="\n")
    w.writerow(["Classe", "Voie", "Id", "Nom", "Icone", "Couleur", "Description", "Style", "Renfort", "Sorts"])
    ranks = io.StringIO()
    wr = csv.writer(ranks, lineterminator="\n")
    wr.writerow(["Classe", "Avancee", "Rang", "Id", "Nom", "Bonus", "Sort"])
    for classe, voies in A.items():
        for voie, advs in voies.items():
            assert len(advs) == 2, (classe, voie)
            for adv in advs:
                aid, nom, _nen, ico, col, desc, _den, style, renfort, sps, bon = adv
                w.writerow([classe, voie, aid, nom, ico, col, desc, style, renfort, "|".join(s[0] for s in sps)])
                s1, s2, s3 = sps
                def var(sp, mult, pa_cut):
                    v = "%s|mult=%d" % (sp[0], mult)
                    if sp[3] >= 2 and "Pose un piège" not in sp[4]:
                        v += "|po=1"
                    if pa_cut and sp[2] >= 3:
                        v += "|pa=-1"
                    return v
                rows = [(1, bon[0], ""), (2, "", var(s1, 25, False)), (3, bon[1], ""), (4, "", var(s2, 30, True)), (5, bon[2], var(s3, 35, False))]
                for r, b, s in rows:
                    wr.writerow([classe, aid, r, "%s_r%d" % (aid, r), RANK_NAMES[r - 1][0], b, s])
    open("data/classes_avancees.txt", "w", encoding="utf-8").write(out.getvalue())
    open("data/classes_avancees_rangs.txt", "w", encoding="utf-8").write(ranks.getvalue())
    # ── icônes : une ligne « Nom,icône de base » par nouveau sort (gen_icon_variants fait les variantes)
    il = open("data/spell_icons.txt", encoding="utf-8").read().rstrip("\n").split("\n")
    il = [l for l in il if l.rsplit(",", 1)[0] not in all_names]
    for classe, voies in A.items():
        for advs in voies.values():
            for adv in advs:
                for sp in adv[9]:
                    assert os.path.exists("assets/icons/spells/%s.png" % sp[7]) or os.path.exists("assets/icons/spells/%s.svg" % sp[7]), sp[7]
                    il.append("%s,%s" % (sp[0], sp[7]))
    open("data/spell_icons.txt", "w", encoding="utf-8").write("\n".join(il) + "\n")
    # ── traductions anglaises (section régénérée)
    en = open("data/i18n/en.txt", encoding="utf-8").read()
    start = "# ── Classes avancées (générées par tools/gen_classes_avancees.py) ──"
    end = "# ── fin des classes avancées ──"
    if start in en:
        en = en[:en.index(start)] + en[en.index(end) + len(end):].lstrip("\n")
    keys = {l.split("\t")[0] for l in en.split("\n") if "\t" in l}
    add = [start]
    def put(fr, eng):
        if fr not in keys:
            add.append("%s\t%s" % (fr, eng))
            keys.add(fr)
    for fr, eng in [("CLASSE AVANCÉE", "ADVANCED CLASS"), ("Classe avancée", "Advanced class")] + RANK_NAMES:
        put(fr, eng)
    for classe, voies in A.items():
        for advs in voies.values():
            for adv in advs:
                put(adv[1], adv[2])
                put(adv[5], adv[6])
                for sp in adv[9]:
                    put(sp[0], sp[1])
                    a, b = tpl(sp[4]), tpl(sp[5])
                    assert a.count("%d") == b.count("%d"), sp
                    put(a, b)
    add.append(end)
    open("data/i18n/en.txt", "w", encoding="utf-8").write(en.rstrip("\n") + "\n\n" + "\n".join(add) + "\n")
    print("classes avancées :", sum(len(a) for v in A.values() for a in v.values()), "— sorts :", len(all_names))


if __name__ == "__main__":
    main()
