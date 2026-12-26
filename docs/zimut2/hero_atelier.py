"""Sculpture et teintes des six héros B, en amont de l'export Blender."""
from math import cos, sin, pi, sqrt, copysign
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def ease(x):
    t = min(1., max(0., x))
    return t*t*(3-2*t)


def boots(solid, x, k, hero):
    """Semelle à pans coupés, empeigne à plis, revers ouvert en pointe."""
    wine = hero == 'Assassin'
    toe, leather, lining, dark = ('713744','873F47','AD5952','4A2636') if wine else (
        '84503D','A75C38','C07847','5B342E')
    side = copysign(1, x)
    # Le talon reste centré sous la cheville. Élargir surtout la pointe.
    def shell(color, rows, cuff=False, n=16):
        rings = []
        for y, width, length, offset in rows:
            ring = []
            for i in range(n):
                t = 2*pi*i/n
                a,b = cos(t),sin(t)
                if y < .17:
                    a = copysign(abs(a)**.72,a)
                    b = copysign(abs(b)**.78,b)
                h = y
                if cuff:
                    front = max(0,b)
                    h += .062*front**6 - .034*abs(a) + .019*a*side
                    h += .015*sin(3*t+.4)*front
                ring.append((x + k*(width*a+.023*side*max(0,b)*max(0,1-y/.2)),
                             h, k*(offset+length*b)))
            rings.append(ring)
        solid(rings,color,True)
    shell('41252B',[(.001,.115,.194,.074),(.012,.124,.202,.074),
                    (.049,.125,.203,.074),(.062,.12,.199,.074)])
    shell('B5744F',[(.05,.125,.204,.074),(.059,.124,.203,.074)])
    shell(toe,[(.054,.121,.198,.074),(.094,.12,.193,.073),(.132,.11,.17,.061),
               (.154,.105,.129,.027),(.196,.094,.1,.008)])
    shell(dark,[(.119,.097,.12,.01),(.208,.091,.101,.006),
                (.26,.085,.09,0),(.33,.112,.116,0),(.398,.104,.11,0)])
    shell(toe,[(.163,.101,.141,.032),(.181,.109,.137,.03),
               (.194,.105,.118,.019),(.209,.1,.113,.015)])
    shell(dark,[(.207,.099,.111,.011),(.23,.092,.098,.007)])
    shell('603329',[(.269,.128,.133,0),(.293,.143,.15,0)],True)
    shell(leather,[(.28,.144,.151,0),(.305,.14,.149,0),(.372,.129,.136,0),
                   (.417,.134,.139,0)],True)
    shell(lining,[(.408,.135,.14,0),(.421,.134,.139,0),(.425,.121,.127,0)],True)
    shell(dark,[(.42,.12,.126,0),(.425,.118,.122,0)],True)


def sculpt(hero, key, vertices):
    result = []
    for x, depth, y in vertices:
        z = -depth
        if key.startswith('Poignet'):
            # Renforcer les phalanges sans déplacer le centre de prise.
            cx = copysign(dict(Tank=.402, Chasseur=.233, Mage=.294, Sylvain=.282,
                               Heal=.237, Assassin=.252)[hero]+.058, x)
            f = ease((1.01-y)/.085)
            x += (x-cx)*.21*f
            z += (z-.076)*.18*f
            y += (y-.943)*.11*f
        elif key.startswith('Jambe'):
            # Deux plis en biais au-dessus et sous la rotule.
            fold = ease((y-.415)/.08)*ease((.725-y)/.12)
            z += fold*(.011*sin(59*y+17*x)+.006*sin(92*y-13*x))
        elif key == 'Ceinture':
            y += .066*x
        elif key.startswith('Manche'):
            # Gonfler le tombé de la manche sans déplacer l'épaule.
            sleeve = ease((y-1.18)/.16)*ease((1.51-y)/.13)
            z *= 1+.115*sleeve
        elif key == 'Carquois':
            x += .085*ease((y-1.10)/.60)
            y += .10*ease((y-1.55)/.18)
        elif key in ('Visage','Chevelure','Regard','Meches','Queue'):
            # Agrandir la boîte crânienne et ouvrir les pommettes. Les yeux
            # suivent exactement la même déformation que leur support.
            fac = ease((y-1.53)/.18)
            x *= 1 + fac*(.088 if hero=='Tank' else .063)
            if hero in ('Tank','Chasseur') and key=='Visage':
                # Rapprocher les oreilles sans amincir la mâchoire.
                limit = .258 if hero=='Tank' else .245
                x -= copysign(max(0,abs(x)-limit)*.34,x)
            z *= 1 + fac*.047
            if key=='Queue' and hero=='Heal':
                f = ease((1.86-y)/.38)
                x -= .118*f
                z += .172*f
            if key in ('Meches','Chevelure','Queue'):
                lift = ease((y-1.89)/.32)
                if hero == 'Tank':
                    x *= 1+.17*lift
                    y += .065*lift
                elif hero == 'Assassin':
                    x -= .051*lift
                    y += .048*lift
                elif hero == 'Chasseur' and key=='Queue':
                    x -= .047*lift
            if key=='Visage' and hero=='Tank' and y<1.6:
                z += .076*ease((1.6-y)/.17)
                x *= 1+.24*ease((1.6-y)/.11)
        result.append((x,-z,y))
    return result


# Échantillons fixes sur l'hémisphère local. La teinte reste identique entre
# deux exports et ne dépend pas de la lumière de la carte.
RAYS = [(cos(i*2.399963)*sqrt(1-h*h), sin(i*2.399963)*sqrt(1-h*h),h)
        for i in range(16) for h in [(.5+i)/16]]


def paint(mesh, key):
    """Occlusion à courte portée dans chaque pièce mobile, sans texture."""
    if key in ('Regard','Arc','Bouclier','Corde','Marteau','CasqueOption'):
        return
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],
                               [p.vertices[:] for p in mesh.polygons])
    hair = key in ('Chevelure','Meches','Queue')
    boot = key.startswith('Botte')
    col = mesh.color_attributes['Color'].data
    factors = []
    for v in mesh.vertices:
        x,depth,y = v.co
        n = v.normal
        u = n.orthogonal().normalized()
        w = n.cross(u)
        origin = v.co + .0018*n
        occ = 0.
        for a,b,h in RAYS:
            dist = tree.ray_cast(origin, a*u+b*w+h*n, .115)[3]
            if dist is not None:
                occ += 1-dist/.115
        ao = 1 - .63*occ/len(RAYS)
        # Rehauts sur les cheveux, le cuir usé et les crêtes des plis.
        brush = sin(33*x+15*depth-12*y)*sin(13*x-34*y)
        warm = 0
        if hair:
            warm = .115*ease(1-abs(y-2.057+.058*sin(10*x+depth))/.105)
        if boot:
            warm = .085*ease((-depth-.11)/.11)*ease(y/.083)
            ao *= .76+.24*ease(abs(y-.255)/.085)
        if key.startswith('Jambe'):
            ao *= .84+.16*ease(abs(y-.52)/.092)
        factors.append((ao*(1+.065*brush),warm))
    for loop in mesh.loops:
        a,w = factors[loop.vertex_index]
        c = col[loop.index].color
        col[loop.index].color = (a*c[0]+w, a*c[1]+.65*w, (.17+.83*a)*c[2]+.38*w,1.)
    # Normales mixtes : une arête lisible au milieu des mèches, sans
    # casser le dégradé le long des joues et des manches.
    # Limiter la séparation des normales aux mèches et au cuir.
    if not (hair or boot):
        return
    strength = .64
    normals = [v.normal.copy() for v in mesh.vertices]
    corners = [None] * len(mesh.loops)
    for p in mesh.polygons:
        for i in p.loop_indices:
            n = normals[mesh.loops[i].vertex_index]
            corners[i] = n.lerp(p.normal,strength).normalized() if p.use_smooth else p.normal
    mesh.normals_split_custom_set(corners)
