"""Mains des six héros de Zimut. Axe de la poignée +Y, regard +Z.

Les coordonnées de peau sont exprimées autour du point de prise de palm().
La première couche UV est réservée au rig. Le canal U donne l'articulation
et une fraction de 0,25 désigne le cuir. V est le poids du parent dans
Blender (le sens de V est inversé lors du passage en glTF).
"""
from mathutils import Vector
from math import cos, sin, pi


# Échelle par rapport au centre de prise, peau, coussinets, plis, ongles.
HANDS = {
    'Tank':     (1.36, 'DE8A5E', 'D57A50', 'B35E3B', 'E99D76'),
    'Chasseur': (1.00, 'F5A269', 'EE995F', 'C4663D', 'FFC18C'),
    'Assassin': (1.02, 'CEADCC', 'B697B6', '814F77', 'E8CDE3'),
    'Heal':     (1.00, 'FFBB8C', 'F3A178', 'B66B53', 'FFDAC0'),
    'Mage':     (1.10, 'DFACA2', 'D1998A', '965465', 'F2CDBC'),
    'Sylvain':  (1.14, 'D59048', 'BF733E', 'A34F2B', 'F8B86B'),
}


def sculpt_hand(solid, verts, side, arm, hero):
    k, skin, pad, pressure, nail = HANDS[hero]
    cx = side*(arm+.058)
    tags = [(0.,1.)] * len(verts)

    def convert(p):
        x,y,z = p
        return (cx+side*k*x, .909+k*y, .076+k*z)

    def add(rings, color, weights, leather=False):
        assert len(rings)==len(weights)
        solid([[convert(p) for p in ring] for ring in rings],color,True)
        for ring,(bone,weight) in zip(rings, weights):
            tags.extend([(bone+(.25 if leather else 0.),1.-weight)]*len(ring))

    def palm(rows, color):
        rings=[]
        for y,x,z,w,d in rows:
            rings.append([(x+w*cos(j*pi/7), y, z+d*sin(j*pi/7)) for j in range(14)])
        add(rings,color,[(2,t) for t in (1,1,1,.97,.85,.58,.21,.01)],True)

    # La main se rétrécit au poignet. Les deux coussinets rejoignent la
    # rangée des métacarpes sans combler le passage du manche.
    palm([(-.073,.022,-.032,.023,.013),(-.061,.014,-.038,.052,.033),
          (-.034,.006,-.047,.063,.039),(.007,.005,-.05,.069,.043),
          (.041,.002,-.053,.066,.044),(.065,.001,-.059,.06,.044),
          (.089,0,-.064,.053,.041),(.105,-.002,-.065,.044,.036)],skin)
    palm([(-.072,.048,-.002,.013,.012),(-.062,.047,0,.027,.039),
          (-.029,.052,-.001,.032,.055),(.003,.052,-.002,.033,.059),
          (.036,.052,-.003,.033,.061),(.057,.048,-.006,.032,.052),
          (.072,.042,-.015,.026,.037),(.081,.036,-.02,.014,.026)],pad)

    # Section décagonale adoucie. Le côté large de chaque phalange est
    # orienté dans la paume, et le bout du doigt s'affine après le dernier pli.
    def strand(points, depths):
        rings=[]
        for j,(x,y,z,r) in enumerate(points):
            axis=Vector(points[min(j+1,len(points)-1)][:3])-Vector(points[max(j-1,0)][:3])
            across=axis.cross(Vector((0,1,0))).normalized()
            up=across.cross(axis.normalized())
            ring=[]
            for a,b in [(1,.31),(.72,.86),(.33,1),(-.42,1),(-.91,.73),
                        (-1,.2),(-.94,-.57),(-.49,-.96),(.42,-.96),(.96,-.68)]:
                ring.append(Vector((x,y,z))+r*(a*across*depths[j]+b*up))
            rings.append(ring)
        return rings

    def digit(path,weights,depths,cut):
        rings=strand(path,depths)
        # La frontière du gant reprend exactement la section du doigt.
        add(rings[:cut+1],pad,weights[:cut+1],True)
        add(rings[cut:],skin,weights[cut:])
        origin=Vector(path[cut][:3])
        border=[[origin+(p-origin)*1.066 for p in r] for r in rings[cut-1:cut+1]]
        add(border,pressure,weights[cut-1:cut+1],True)

    for j,(y,w,offset,end) in enumerate([(.054,.0198,.003,.001),(.016,.0206,.006,-.011),
                                         (-.022,.0194,.002,-.005),(-.057,.0168,-.003,.011)]):
        a,b = 3+j,8+j
        t = .058+offset
        rows=[(.052,y-.006,-.021,w*.79),(.061,y-.003,.005,w*1.08),
              (.062,y+.001,.026,w*1.09),(.052,y+.003,.043,w*1.04),
              (.04,y+.004,.054,w),(.029,y+.004,t-.002,w*.96),
              (.016,y+.002,t+.002,w*1.05),(.003,y,t+.002,w*.96),
              (-.015,y-.002,t-.001,w*.96),(-.037+end*.36,y-.005,t-.011,w*.965),
              (-.051+end*.23,y-.006,.036+end*.40,w*.90),
              (-.056,y-.006,.021+end,w*.82),(-.056,y-.007,.014+end,w*.58),
              (-.055,y-.007,.011+end,w*.21)]
        weights=[(a,0),(a,.25),(a,.76),(a,.965),(a,1),(a,1),(b,.12),(b,.39),
                 (b,.79),(b,1),(b,1),(b,1),(b,1),(b,1)]
        digit(rows,weights,[1.,1.16,1.18,1.19,1.17,1.02,1.09,.98,1.02,1.,1.,.98,.96,1.],5 if j in (0,1) else 4)
        # Courte demi-lune de l'ongle, sur la face tournée vers le pouce.
        if j in (1,2):
            rings=[]
            for dz,r in [(.014,.002),(.016,.008),(.026,.010),(.033,.007),(.034,.002)]:
                x=-.056+(dz-.017)*.22
                rings.append([(x-.778*w+.0026*cos(i*pi/4),y-.006+r*sin(i*pi/4),dz+end) for i in range(8)])
            add(rings,nail,[(b,1)]*len(rings))

    # Pouce opposé au faisceau des quatre doigts. Le métacarpien large
    # glisse vers le côté de l'index, avec une articulation et un ongle.
    path=[(-.03,.032,-.05,.026),(-.048,.043,-.034,.034),(-.059,.051,-.01,.035),
          (-.065,.056,.018,.032),(-.066,.054,.038,.029),(-.065,.05,.058,.027),
          (-.057,.045,.073,.026),(-.042,.034,.084,.025),(-.028,.024,.09,.023),
          (-.019,.02,.092,.017),(-.014,.018,.092,.009),(-.013,.018,.091,.004)]
    weights=[(7,0),(7,.18),(7,.58),(7,.95),(7,1),(12,.07),(12,.35),
             (12,.88),(12,1),(12,1),(12,1),(12,1)]
    digit(path,weights,[1,.98,1.12,1.09,1,.96,.96,.86,.81,.76,.76,.8],4)
    rings=[]
    for u,w in [(-.011,.005),(-.008,.010),(.004,.012),(.011,.009),(.012,.004)]:
        rings.append([(-.042+u*.88+w*.48*sin(i*pi/5),.03-u*.48+w*.88*sin(i*pi/5),
                       .1025+u*.31+.0035*cos(i*pi/5)) for i in range(10)])
    add(rings,nail,[(12,1)]*len(rings))
    assert len(tags)==len(verts)
    return tags
