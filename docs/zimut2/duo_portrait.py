"""Sculpture des portraits, en coordonnées du personnage (+Y haut, +Z avant)."""
from math import cos, sin, pi, exp
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from hero_atelier import ease, RAYS

TAU = 2*pi
COPPER = 'BD391F'
SUN = 'EE5930'
RED = '9C251C'
PEARL = 'F9EADF'
IVORY = 'E5CFCD'
SILVER = 'C9B4BE'
GOLD = 'E6A451'


class Portrait:
    def __init__(self, hunt, part, solid):
        self.hunt = hunt
        self.part = part
        self.solid = solid
        self.skin = 'FFC395' if hunt else 'F29B6D'
        # Front et joues plus plats que la nuque. Chaque ligne donne
        # hauteur, demi-largeur, profondeur et décalage vers l'avant.
        self.rows = [
            (1.579,.028,.034,.141),(1.589,.059,.069,.113),(1.606,.088,.097,.095),
            (1.632,.128,.139,.058),(1.659,.159,.162,.042),(1.696,.194,.181,.031),
            (1.72,.218,.193,.026),(1.747,.232,.203,.018),(1.769,.24,.21,.013),
            (1.793,.244,.21,.011),(1.809,.246,.21,.01),
            (1.856,.249,.217,.008),(1.928,.255,.229,.0),(2.018,.244,.216,-.011),
            (2.117,.179,.172,-.017),(2.163,.098,.096,-.019),(2.18,.03,.029,-.021)
        ] if hunt else [
            (1.568,.083,.061,.129),(1.607,.151,.134,.09),(1.66,.214,.17,.061),
            (1.733,.251,.21,.037),(1.77,.265,.224,.022),(1.815,.269,.211,.018),
            (1.86,.269,.223,.015),(1.934,.277,.233,.0),(2.025,.254,.222,-.01),
            (2.121,.186,.167,-.018),(2.176,.108,.103,-.012),(2.19,.043,.041,-.015)
        ]

    def z(self,x,y):
        for a,b in zip(self.rows,self.rows[1:]):
            if a[0]<=y<=b[0]:
                t=(y-a[0])/(b[0]-a[0])
                w,d,o=(a[i]+(b[i]-a[i])*t for i in range(1,4))
                z=o+d*max(.01,1-(x/w)**2)**.415
                # Pommette, creux de la paupière et arc de la lèvre.
                cheek=exp(-((abs(x)-.144)/.091)**2-((y-1.742)/.046)**2)
                lid=exp(-((abs(x)-.112)/.078)**2-((y-1.812)/.043)**2)
                lip=exp(-(x/.082)**2-((y-1.67)/.029)**2)
                return z+.011*cheek-.007*lid+.007*lip
        return .175

    def lock(self,c,points,depth=.68,axis=(0,0,1),n=8):
        """Ruban volumique effilé. Le faîte suit la ligne du geste."""
        if len(points)>2 and max(p[3] for p in points)>.019:
            # Sections de transition, avec un rayon borné aux deux valeurs voisines.
            samples=[]
            for j in range(len(points)-1):
                a,b,nxt,d=[points[k] for k in (max(0,j-1),j,j+1,min(len(points)-1,j+2))]
                mid=[(9*(b[i]+nxt[i])-a[i]-d[i])/16 for i in range(4)]
                mid[3]=min(max(b[3],nxt[3]),max(mid[3],min(b[3],nxt[3])))
                samples.extend([b,mid])
            points=samples+[points[-1]]
        path=[Vector(p[:3]) for p in points]
        rings=[]
        previous=None
        for j,p in enumerate(path):
            tangent=(path[min(len(path)-1,j+1)]-path[max(0,j-1)]).normalized()
            across=tangent.cross(Vector(axis))
            if across.length<.05:
                across=tangent.cross(Vector((0,1,0)))
            across.normalize()
            if previous is not None and across.dot(previous)<0:
                across=-across
            previous=across
            front=across.cross(tangent)
            r=points[j][3]
            ring=[]
            for i in range(n):
                t=TAU*i/n
                crest=sin(t)*(1.23 if i==n//4 else 1)
                ring.append(p+r*(across*cos(t)+depth*front*crest))
            rings.append(ring)
        self.solid(rings,c,True)

    def oval(self,c,p,r,n=10):
        x,y,z=p
        a,b,d=r
        self.solid([[(x+a*cos(t)*cos(TAU*i/n),y+b*sin(t),z+d*cos(t)*sin(TAU*i/n))
                     for i in range(n)] for t in (-1.50,-.81,-.32,.19,.68,1.10,1.51)],c,True)

    def line(self,c,path,lift,depth=.48):
        self.lock(c,[(x,y,self.z(x,y)+lift,r) for x,y,r in path],depth)

    def eyes(self,s):
        h=self.hunt
        self.part('Regard')
        # Bande continue du blanc de l'œil, entre les commissures.
        shape=[(.036,1.779,1.778),(.052,1.809,1.772),(.075,1.83,1.769),
               (.097,1.843,1.767),(.122,1.849,1.768),(.147,1.852,1.772),
               (.167,1.851,1.779),(.185,1.843,1.792),(.198,1.834,1.813),(.203,1.83,1.829)] if h else [
               (.041,1.793,1.792),(.061,1.799,1.784),(.079,1.807,1.777),
               (.096,1.817,1.774),(.12,1.827,1.774),(.142,1.834,1.777),
               (.163,1.839,1.78),(.18,1.84,1.79),(.191,1.838,1.806),(.197,1.836,1.835)]
        if h and s==1:
            shape=[(x,t-.005,b-.003) for x,t,b in shape]
        top=[(s*x,y) for x,y,_ in shape]
        bot=[(s*x,y) for x,_,y in shape]
        def eye_z(x,y):
            # Courbure commune aux cils, à la cornée et aux pigments.
            # Elle évite que la joue ne traverse l'iris en plongée.
            return (.244 if h else .26)-(1.99 if h else 1.75)*x*x-.08*(y-1.785)
        cx=(.108 if h else .104)*s-.004
        cy=(1.812 if s<0 else 1.807) if h else 1.808
        colors=('481920','8D3A11','DA7219','FFBA37','33151D') if h else ('242138','255984','378FCA','70D6FD','18283D')
        wing=[(s*.216,1.845,.007),(s*.232,1.868,.0008)] if h else [(s*.214,1.844,.004),(s*.224,1.854,.0005)]
        contour=self.cornea(shape,top,bot,eye_z,cx,cy,.038 if h else .033,.043 if h else .033,colors,wing,h)
        if h:
            contour('381522',[(s*.168,1.855,.005),(s*.189,1.851,.008),(s*.212,1.868,.001)],.017)
            self.line('B15C42',[(s*.055,1.831,.001),(s*.093,1.861,.003),(s*.135,1.876,.0032),(s*.173,1.869,.0005)],.007)
            self.line('FCA678',[(s*.072,1.832,.0005),(s*.101,1.853,.004),(s*.136,1.863,.006),(s*.177,1.861,.002)],.009)
        else:
            self.line('AF553C',[(s*.063,1.771,.001),(s*.102,1.763,.0035),(s*.149,1.77,.002),(s*.183,1.78,.0006)],.006)
        self.part('Visage')
        if h:
            brow=[(.031,1.862,.003),(.052,1.877,.012),(.087,1.899,.015),(.122,1.911,.014),
                  (.15,1.915,.011),(.18,1.907,.005),(.202,1.899,.001)]
            self.line('832C1D',[(s*x,y+(.011 if s<0 else 0),r) for x,y,r in brow],.017,.68)
            for x,y,u in [(.071,1.742,.003),(.091,1.725,.004),(.115,1.738,.0047),(.147,1.724,.003),(.16,1.749,.004),(.181,1.737,.003)]:
                self.spot('D78054',s*x,y+.003*s,u,.0025)
        else:
            self.line(IVORY,[(s*x,y,r) for x,y,r in [
                (.017,1.829,.009),(.042,1.84,.028),(.086,1.86,.037),(.127,1.893,.035),
                (.167,1.913,.029),(.211,1.905,.017),(.247,1.881,.001)]],.039,.86)
            self.line(PEARL,[(s*.024,1.834,.002),(s*.061,1.855,.018),(s*.119,1.897,.020),(s*.169,1.926,.013),(s*.226,1.92,.001)],.064,.51)
            self.line(IVORY,[(s*.052,1.861,.007),(s*.098,1.892,.015),(s*.138,1.941,.0005)],.048,.86)
            self.line('A95742',[(s*.026,1.863,.001),(s*.013,1.895,.004),(s*.022,1.924,.0005)],.007)

    def cornea(self,shape,top,bot,eye_z,cx,cy,w,r,palette,wing,bold):
        """Même bombé pour l'iris, les reflets et les cils, sous les paupières."""
        def contour(col,path,lift,depth=.54):
            self.lock(col,[(x,y,eye_z(x,y)+lift,r) for x,y,r in path],depth)
        def band(a,b,col,delta):
            rings=[]
            for (x,y),(_,v) in zip(a,b):
                u=eye_z(x,y)+delta
                w=eye_z(x,v)+delta
                rings.append([(x,y,u),(x,v,w),(x,v,w-.003),(x,y,u-.003)])
            self.solid(rings,col)
        shade=[(x,.74*y+.26*v) for (x,y),(_,v) in zip(top,bot)]
        band(top,bot,'FFEFDC',0)
        band(top,shade,'D1A293',.0021)
        # Disques courbés et imbriqués sous la paupière. Garder les reflets du
        # même côté sur les deux yeux, y compris au clignement.
        def disc(col,x0,y0,rx,ry,z):
            ring=[]
            for i in range(20):
                a=TAU*i/20
                x=x0+rx*cos(a)
                y=y0+ry*sin(a)
                for l,r in zip(shape,shape[1:]):
                    if l[0]<=abs(x)<=r[0]:
                        f=(abs(x)-l[0])/(r[0]-l[0])
                        y=min(y,l[1]+f*(r[1]-l[1])-.001)
                        break
                ring.append((x,y,eye_z(x,y)+z))
            # Petits triangles de l'anneau vers le centre pour épouser la joue.
            core=[(x0+.025*(x-x0),y0+.025*(y-y0),eye_z(x0,y0)+z+.0004) for x,y,_ in ring]
            self.solid([[(x,y,w-.002) for x,y,w in ring],ring,core],col)
        disc(palette[0],cx,cy,w,r,.0042)
        disc(palette[1],cx,cy-.002,w*.885,r*.89,.0063)
        disc(palette[2],cx,cy-r*.214,w*.817,r*.664,.0084)
        disc(palette[3],cx,cy-r*.46,w*.67,r*.345,.010)
        disc(palette[4],cx-.001,cy+.005,w*.483,r*.635,.012)
        disc('FFFEF8',cx-.012,cy+.012,.0095,.0094,.014)
        disc('FFF7DB',cx+.015,cy-.012,.0036,.0036,.015)
        edge=[.0006,.002,.004,.006,.008,.009,.011,.012,.011,.009]
        eyelash=[(x,y+.002,r if bold else r*.77) for (x,y),r in zip(top,edge)]
        contour('321521' if bold else '421F20',eyelash+wing,.015,.69)
        contour('A8543A',[(x,y,rr) for (x,y),rr in zip(bot,[.0004,.0008,.001,.0013,.0017,.002,.002,.003,.004,.008])],.004)
        return contour

    def spot(self,col,x,y,r,lift):
        perimeter=[(x+r*cos(i*TAU/9),y+.79*r*sin(i*TAU/9)) for i in range(9)]
        self.solid([[(a,b,self.z(a,b)+d) for a,b in perimeter] for d in (-.001,lift)],col)

    def nose(self):
        # Arête raccordée au front, ailes, pointe et plan inférieur.
        h=self.hunt
        rows=[(1.807,.009,.222),(1.771,.011,.232),(1.747,.018,.249),
              (1.737,.024,.258),(1.728,.024,.251),(1.72,.011,.23)] if h else [
              (1.867,.018,.238),(1.816,.034,.261),(1.785,.046,.284),
              (1.765,.069,.318),(1.748,.076,.326),(1.73,.062,.293),(1.724,.033,.246)]
        rings=[]
        for y,w,d in rows:
            rim=self.z(w,y)-.004
            rings.append([(w*x,y-(.004 if h else .008)*(1-abs(x))*(y<=1.747),rim+(d-rim)*t)
                          for x,t in [(-1,-.28),(-1,.11),(-.78,.53),(-.38,.93),
                                      (0,1),(.38,.93),(.78,.53),(1,.11),(1,-.28)]])
        self.solid(rings,'F79B6F' if h else 'E1865F',True)
        for side in (-1,1):
            x=.014 if h else .048
            y=1.726 if h else 1.736
            z=.245 if h else .287
            self.oval('C16046' if h else '9C4938',(x*side,y,z-.004),(.003 if h else .009,.002 if h else .003,.003),7)

    def face(self):
        h=self.hunt
        self.part('Visage')
        rings=[]
        for y,w,d,z in self.rows:
            ring=[]
            for i in range(48):
                t=TAU*i/48
                x=w*cos(t)
                ring.append((x,y,self.z(x,y) if sin(t)>.0001 else z+d*sin(t)))
            rings.append(ring)
        self.solid(rings,self.skin,True)
        for s in (-1,1):
            x=.231 if h else .249
            self.oval(self.skin,(s*x,1.78,-.016),(.057,.085,.05),12)
            self.oval('CC6642',(s*(x+.015),1.779,.018),(.033,.051,.021))
            self.lock(self.skin,[(s*(x+.031),1.798,.036,.003),(s*x,1.789,.043,.014),(s*(x+.006),1.757,.041,.002)])
            if h:self.oval(GOLD,(s*(x+.012),1.713,.007),(.013,.014,.013),8)
            self.eyes(s)
        self.nose()
        if h:
            self.line('DE775D',[(-.045,1.673,.001),(-.019,1.665,.008),(.007,1.663,.009),(.036,1.665,.006),(.06,1.673,.001)],.007,.5)
            self.line('8C332C',[(-.081,1.702,.001),(-.067,1.689,.003),(-.043,1.679,.0035),(-.012,1.674,.0042),
                      (.017,1.672,.0048),(.046,1.675,.004),(.067,1.684,.003),(.072,1.689,.001)],.013)
            self.line('FFAC89',[(-.027,1.664,.0006),(-.007,1.66,.0026),(.009,1.661,.001)],.014)
            self.line('B8593C',[(-.087,1.691,.0004),(-.08,1.701,.002),(-.07,1.703,.0003)],.004)
        else:
            self.lock('E59B74',[(-.142,1.667,.19,.014),(-.081,1.669,.241,.035),(0,1.67,.262,.041),(.089,1.669,.235,.034),(.142,1.667,.19,.014)],.73)
            self.lock('7D302B',[(-.111,1.653,.245,.001),(-.085,1.662,.268,.004),(-.049,1.668,.292,.005),
                        (-.012,1.669,.305,.005),(.016,1.67,.305,.005),(.043,1.666,.297,.005),(.073,1.66,.279,.005),(.109,1.653,.242,.001)],.72)
            self.line('AC4B38',[(-.172,1.789,.002),(-.151,1.761,.007),(-.158,1.722,.004),(-.134,1.679,.001)],.006)
            self.beard()

    def beard(self):
        # Base d'un seul tenant sous les plans de barbe. Deux grandes masses
        # asymétriques et des mèches courtes aux joues dessinent le contour.
        L=self.lock
        L(SILVER,[(0,1.661,.179,.154),(0,1.594,.189,.218),(0,1.513,.222,.192),
                  (0,1.43,.257,.123),(.03,1.365,.29,.05),(.019,1.28,.315,.001)],.54,n=12)
        for s in (-1,1):
            # Des pattes plus fines et des pointes rejetées vers l'arrière.
            L(PEARL,[(s*.232,1.839,.114,.006),(s*.232,1.758,.137,.033),
                     (s*.245,1.701,.176,.039),(s*.284,1.646,.167,.017),
                     (s*.308,1.654,.138,.001)],.69)
            L(IVORY,[(s*.196,1.682,.193,.018),(s*.209,1.63,.222,.047),
                    (s*.256,1.566,.236,.041),(s*.277,1.542,.226,.018),
                    (s*.304,1.545,.208,.001)],.89)
            L(SILVER,[(s*.22,1.882,.093,.027),(s*.224,1.773,.121,.052),(s*.226,1.671,.159,.065),(s*.288,1.607,.181,.001)])
            L(IVORY,[(s*.207,1.74,.139,.025),(s*.199,1.674,.179,.058),(s*.233,1.606,.203,.052),(s*.293,1.568,.191,.001)])
            L(PEARL,[(s*.157,1.688,.188,.023),(s*.168,1.625,.241,.063),(s*.201,1.551,.259,.041),(s*.196,1.482,.263,.001)])
            L(IVORY,[(s*.089,1.646,.209,.017),(s*.116,1.581,.251,.073),(s*.138,1.512,.264,.063),(s*.18,1.462,.25,.001)])
            L(PEARL,[(s*.004,1.713,.272,.019),(s*.068,1.713,.267,.034),(s*.126,1.705,.235,.036),(s*.162,1.675,.226,.03),(s*.203,1.646,.213,.023),(s*.253,1.644,.198,.001)],.88)
            L(IVORY,[(s*.039,1.64,.241,.022),(s*.107,1.605,.288,.057),(s*.156,1.541,.296,.044),(s*.191,1.496,.269,.012),(s*.206,1.477,.245,.001)],.72)
        L(PEARL,[(-.092,1.658,.237,.01),(-.143,1.606,.286,.043),(-.157,1.546,.312,.046),
                (-.148,1.476,.312,.029),(-.121,1.433,.312,.001)],.80)
        L(IVORY,[(-.1,1.622,.252,.035),(-.099,1.554,.318,.066),(-.076,1.48,.346,.057),
                   (-.038,1.416,.353,.03),(-.011,1.356,.354,.001)],.74)
        L(IVORY,[(-.056,1.659,.219,.027),(-.08,1.571,.283,.072),(-.053,1.47,.294,.086),(.019,1.403,.315,.044),(.023,1.312,.317,.001)],.7)
        L(PEARL,[(.012,1.657,.23,.042),(.035,1.588,.298,.099),(.053,1.486,.323,.093),(.059,1.394,.334,.065),(.046,1.337,.343,.032),(.009,1.282,.325,.001)],.62)
        L('FFEEE4',[(-.04,1.656,.253,.017),(-.008,1.603,.337,.048),(.022,1.546,.369,.04),(.037,1.493,.379,.021),(.032,1.448,.37,.001)],.52)

    def hair(self):
        h=self.hunt
        L=self.lock
        self.part('Chevelure')
        self.oval(RED if h else SILVER,(0,1.996,-.061),(.282 if h else .306,.242,.272),20)
        for j in range(-3,4):
            x=.059*j
            L((COPPER if h else IVORY) if j%2 else (RED if h else SILVER),
              [(x*.6,2.139,-.132,.06),(x*1.14,2.033,-.253,.092),
               (x*1.33,1.89,-.269+.01*j*j,.079),(x*1.61,1.75+.014*j*j,-.229,.063),
               (x*1.89,1.654+.016*j*j,-.243,.001)],.72,(0,0,-1))
        self.part('Meches')
        for s in (-1,1):
            for j in range(3):
                y=1.913-.101*j
                L((COPPER if j!=1 else RED) if h else (IVORY if j!=2 else SILVER),
                  [(s*.165,y+.149,-.096-.053*j,.055),(s*.249,y+.049,-.077-.065*j,.09),
                   (s*.286,y-.039,-.093-.06*j,.066),(s*.327,y-.08,-.133-.045*j,.037),
                   (s*(.355 if h else .398),y-.043,-.172-.031*j,.001)],.95)
            if h:
                L(COPPER,[(s*.18,2.015,.124,.045),(s*.222,1.895,.108,.061),
                  (s*.193,1.794,.145,.036),(s*.21,1.713,.167,.029),
                  (s*.255,1.641,.17,.018),(s*.229,1.573,.178,.001)],.75)
            else:
                L(PEARL,[(s*.166,2.082,.08,.063),(s*.247,1.969,.067,.068),
                  (s*.252,1.839,.092,.043),(s*.214,1.79,.139,.002)])
        self.part('Chevelure')
        if h:
            # Petites mèches aux tempes et boucle détachée de la masse.
            L('D13C20',[(.052,2.117,.021,.042),(.145,2.202,.034,.045),
                        (.229,2.219,.053,.032),(.304,2.189,.068,.018),
                        (.339,2.204,.077,.009),(.349,2.231,.084,.001)],.82)
            L('CF351D',[(-.118,2.123,.094,.035),(-.222,2.013,.126,.055),
                        (-.254,1.927,.132,.041),(-.303,1.894,.12,.02),(-.349,1.907,.083,.001)])
            # Frange en S avec deux pointes détachées.
            L('A8291C',[(-.21,2.091,-.019,.051),(-.088,2.192,.065,.114),(.05,2.195,.106,.102),
                          (.201,2.111,.087,.078),(.281,2.004,.074,.021),(.312,2.041,.051,.001)])
            L(COPPER,[(-.114,2.135,.121,.046),(-.017,2.166,.2,.092),(.1,2.106,.227,.098),
                       (.113,2.013,.253,.076),(.072,1.926,.258,.047),(.016,1.85,.252,.001)],.86)
            L(SUN,[(-.105,2.149,.16,.012),(.007,2.193,.27,.032),(.106,2.129,.292,.021),(.141,2.048,.302,.001)],.42)
            L('D74323',[(.054,2.157,.101,.039),(.184,2.102,.182,.098),(.234,1.985,.207,.086),
                        (.279,1.876,.198,.064),(.353,1.817,.174,.034),(.438,1.861,.142,.001)],.8)
            L('E74921',[(.099,2.135,.106,.031),(.228,2.083,.113,.083),(.336,1.976,.095,.051),
                       (.361,1.919,.108,.03),(.338,1.855,.111,.001)])
            L(COPPER,[(-.015,2.105,.157,.028),(-.106,2.094,.207,.079),(-.166,2.006,.225,.061),
                      (-.229,1.939,.186,.047),(-.314,1.917,.115,.021),(-.371,1.961,.067,.001)],.81)
            L('E64A24',[(-.092,2.119,.235,.005),(-.145,2.05,.26,.027),(-.21,1.979,.245,.023),(-.295,1.932,.169,.001)])
            L('E64824',[(.17,2.124,.195,.022),(.223,2.016,.26,.042),
                       (.284,1.907,.245,.031),(.354,1.856,.202,.015),(.416,1.864,.179,.001)],.59)
            self.part('Queue')
            L('A22517',[(-.37,2.275,-.107,.046),(-.516,2.196,-.162,.097),
                       (-.597,1.978,-.16,.124),(-.64,1.818,-.126,.115),
                       (-.692,1.705,-.088,.074),(-.68,1.586,-.023,.039),
                       (-.598,1.528,.014,.001)],.85)
            L('D03818',[(-.506,2.214,.02,.033),(-.544,2.081,.051,.056),(-.597,1.953,.075,.05),
                       (-.702,1.907,.052,.04),(-.776,1.918,.025,.02),(-.834,1.971,.012,.001)],.8)
            L('CF4320',[(-.453,2.129,.03,.033),(-.49,1.957,.056,.054),(-.56,1.795,.09,.062),
                       (-.606,1.664,.088,.033),(-.589,1.58,.061,.019),(-.53,1.526,.031,.001)],.83)
            L('83201B',[(-.138,2.104,-.041,.09),(-.194,2.268,-.088,.14),(-.31,2.327,-.119,.158),
                        (-.49,2.258,-.139,.165),(-.581,2.101,-.157,.139),(-.568,1.877,-.155,.068),(-.641,1.73,-.113,.001)],.92)
            L(COPPER,[(-.141,2.214,-.089,.069),(-.203,2.372,-.116,.123),(-.377,2.423,-.138,.118),
                       (-.506,2.346,-.11,.092),(-.613,2.231,-.126,.04),(-.673,2.112,-.115,.001)],.99)
            L('D63C1B',[(-.184,2.258,-.031,.057),(-.34,2.362,-.004,.11),(-.491,2.303,-.009,.12),
                         (-.607,2.138,-.026,.092),(-.662,2.003,-.04,.04),(-.655,1.9,-.08,.001)],.83)
            L('BD2E16',[(-.244,2.212,-.119,.069),(-.428,2.236,-.102,.133),(-.521,2.098,-.055,.128),
                         (-.59,1.965,-.023,.102),(-.681,1.912,-.027,.058),(-.798,1.973,-.086,.001)],.94)
            L(COPPER,[(-.413,2.247,-.065,.01),(-.474,2.102,.038,.086),(-.501,1.944,.034,.105),
                      (-.58,1.79,.018,.104),(-.654,1.656,.01,.067),(-.624,1.55,.013,.047),
                      (-.556,1.521,.028,.022),(-.485,1.534,.027,.001)],.87)
            L('EC5323',[(-.272,2.368,.036,.006),(-.395,2.349,.089,.033),
                       (-.518,2.246,.091,.031),(-.586,2.126,.062,.001)])
            L('ED5522',[(-.51,2.149,.102,.008),(-.537,1.968,.119,.037),(-.638,1.825,.077,.022),(-.697,1.704,.051,.001)])
            L('622A1E',[(-.122,2.153,-.016,.12),(-.173,2.218,-.044,.13),(-.209,2.268,-.05,.124)],1,n=14)
            L('CB853F',[(-.143,2.183,-.038,.133),(-.177,2.221,-.044,.132)],1,n=14)
        else:
            L(PEARL,[(-.022,2.188,-.155,.054),(-.176,2.18,-.171,.089),(-.303,2.135,-.143,.071),
                    (-.384,2.137,-.09,.042),(-.428,2.212,-.068,.001)],.85)
            for s in (-1,1):
                L(IVORY,[(s*.106,2.074,-.128,.074),(s*.243,1.966,-.137,.085),
                         (s*.336,1.872,-.156,.057),(s*.419,1.842,-.144,.026),(s*.476,1.884,-.122,.001)])
                L(SILVER,[(s*.173,1.969,-.193,.046),(s*.26,1.866,-.211,.076),(s*.292,1.798,-.21,.066),
                          (s*.357,1.721,-.176,.04),(s*.409,1.687,-.139,.001)])
            for j in range(3):
                z=.134-.126*j
                L([IVORY,SILVER,IVORY][j],[(.055,2.002,z,.046),(.149,2.148,z,.108),
                   (.079,2.252-.02*j,z,.099),(-.074,2.257-.042*j,z,.078),
                   (-.203,2.196-.06*j,z,.057),(-.284,2.19-.074*j,z,.026),(-.343,2.248-.081*j,z,.001)],.92)
            L(PEARL,[(.082,1.966,.257,.001),(.145,2.086,.223,.071),(.118,2.207,.207,.096),
                     (.006,2.257,.19,.076),(-.097,2.22,.173,.041),(-.189,2.244,.143,.001)],.82)
            L(IVORY,[(.099,2.024,.238,.003),(.16,2.114,.264,.05),(.151,2.218,.241,.052),
                (.087,2.279,.211,.033),(.007,2.308,.178,.009),(-.061,2.307,.164,.001)],.72)
            L(IVORY,[(.07,2.068,.184,.02),(-.041,2.121,.222,.067),(-.173,2.034,.201,.077),
                     (-.289,1.992,.142,.063),(-.352,2.001,.115,.041),(-.406,2.068,.074,.001)],.84)
            L(PEARL,[(.053,2.027,.232,.001),(-.069,2.084,.271,.027),(-.197,2.025,.245,.034),
                     (-.278,1.978,.187,.016),(-.378,2.014,.146,.001)])
            for s in (-1,1):
                for i in range(2):
                    y=2.044-i*.095
                    L([PEARL,IVORY][i],[(s*.123,y+.115,.099,.039),(s*.249,y+.016,.131,.083),
                       (s*.31,y-.038,.069,.056),(s*.382,y-.031,.021,.023),(s*.426,y+.026,-.036,.001)])

    def build(self):
        self.face()
        self.hair()


def finish_parts(scene):
    # Le visage et ses mèches tournent d'un seul bloc. Leur occlusion
    # mutuelle peut donc rester peinte sur le modèle, même en mouvement.
    hair=['Meches','Chevelure','Queue']
    for names in [['Visage']+hair,['Pourpoint','Col','Ceinture'],['Cuirasse','Ceinture']]:
        trees={}
        for name in names:
            if name in scene.objects:
                m=scene.objects[name].data
                trees[name]=BVHTree.FromPolygons([v.co for v in m.vertices],[p.vertices[:] for p in m.polygons])
        for name in trees:
            m=scene.objects[name].data
            factors=[]
            for v in m.vertices:
                x,d,y=v.co
                n=v.normal
                u=n.orthogonal().normalized()
                w=n.cross(u)
                occ=0.
                for a,b,h in RAYS:
                    direction=a*u+b*w+h*n
                    near=.178
                    for other,tree in trees.items():
                        if other==name:continue
                        hit=tree.ray_cast(v.co+.002*n,direction,near)[3]
                        if hit is not None:near=hit
                    occ+=1-near/.178
                factors.append(max(.28,1.-1.13*occ/len(RAYS)))
            col=m.color_attributes['Color'].data
            for loop in m.loops:
                f=factors[loop.vertex_index]
                c=col[loop.index].color
                col[loop.index].color=(c[0]*f,c[1]*f,c[2]*(.25+.75*f),1.)

    # Pigments de surface. Sur la tôle bombée et les renforts, rehausser
    # les arêtes exposées et assombrir le bas, sans texture supplémentaire.
    for obj in scene.objects:
        key=obj.name
        if key.startswith(('Jambe','Manche','Poignet','Botte')) or key in ('Ceinture','Chevelure','Meches','Queue'):
            m=obj.data
            cols=m.color_attributes['Color'].data
            for loop in m.loops:
                x,d,y=m.vertices[loop.vertex_index].co
                c=cols[loop.index].color
                grain=sin(68*x+31*y-16*d)*sin(21*x-57*y)
                factor=.98+.052*grain
                if key.startswith('Manche'):
                    factor-=.44*exp(-((y-1.339-.028*sin(19*x))/.034)**2)
                    factor-=.35*exp(-((y-1.214)/.031)**2)
                    factor+=.09*exp(-((y-1.285)/.028)**2)
                if key.startswith('Poignet'):
                    factor-=.21*exp(-((y-.986)/.022)**2)
                    factor+=.11*ease((-d-.094)/.073)
                if key.startswith('Jambe'):
                    factor-=.32*exp(-((y-.465-.015*sin(8*x))/.059)**2)
                    factor+=.13*exp(-((y-.589)/.074)**2)
                if key.startswith('Botte'):
                    factor-=.22*exp(-((y-.266)/.044)**2)
                if key in ('Chevelure','Meches','Queue'):
                    factor+=.064*sin(33*y+16*x-7*d)
                cols[loop.index].color=(c[0]*factor,c[1]*factor,c[2]*(.19+.81*factor),1.)
        if key not in ('Bouclier','Cuirasse','Marteau','Spalliere','Arc','Visage'):continue
        m=obj.data
        col=m.color_attributes['Color'].data
        for loop in m.loops:
            x,d,y=m.vertices[loop.vertex_index].co
            c=col[loop.index].color
            if key=='Visage':
                blush=ease(1-abs(y-1.742)/.046)*ease(1-abs(abs(x)-.137)/.078)*ease(-d/.162)
                if c[1]>.155 and c[2]<.4:
                    col[loop.index].color=(c[0]+.08*blush,c[1]*(1-.29*blush),c[2]*(1-.13*blush),1.)
                continue
            stain=sin(63*x+11*d-21*y)*sin(21*x+14*d+61*y)
            t={'Bouclier':(y+.4)/.8, 'Cuirasse':(y-1.10)/.51, 'Spalliere':(y+.17)/.38,
               'Marteau':(y+.575)/.32, 'Arc':.5}[key]
            t=ease(t)
            v=.58+.52*t+.106*stain
            glow=.0
            if key=='Bouclier':
                v*=1-.32*ease((.18-abs(x)-abs(y))/.064)
                glow=.13*ease(1-abs(.84*x-.49*y+.253)/.134)*ease((y+.274)/.32)
            if key=='Spalliere':
                glow=.075*ease(1-abs(x+.16*y+.04)/.103)*t
            if key=='Marteau':
                glow=.12*ease(1-abs(x+.04)/.134)*t
            col[loop.index].color=(c[0]*v+glow*.84,c[1]*v+glow*.84,c[2]*(.15+.85*v)+glow,1.)

    # Dessiner les changements de plan par les normales, sans rajouter
    # de polygones ni détacher les anneaux autour des articulations.
    for obj in scene.objects:
        key=obj.name
        if key=='Regard' or key.startswith('Botte'):continue
        strength={'Chevelure':.39,'Meches':.38,'Queue':.37,'Visage':.28,'Spalliere':.48,'Cuirasse':.59,'Arc':.49}.get(key,.53)
        m=obj.data
        normals=[v.normal.copy() for v in m.vertices]
        corners=[None]*len(m.loops)
        for p in m.polygons:
            for i in p.loop_indices:
                n=normals[m.loops[i].vertex_index]
                corners[i]=n.lerp(p.normal,strength).normalized() if p.use_smooth else p.normal
        m.normals_split_custom_set(corners)
