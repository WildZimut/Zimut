"""Éléments d'équipement du duo. Les armes sont construites autour de leur prise."""
from math import sin, cos, pi
from duo_portrait import Portrait, TAU, GOLD

LIGHT = 'FFE09A'
BRASS = 'B56C35'
HIDE = '643325'
EDGE = 'AA653B'
NAVY = '303F74'
BLUE = '414F88'
SHADE = '242749'
STEEL = '7986AD'


class Outfit(Portrait):
    def __init__(self,hunt,part,solid,box,plate):
        super().__init__(hunt,part,solid)
        self.box=box
        self.plate=plate

    def tube(self,c,p,rows,sides=12,axis='y',phase=0):
        rings=[]
        for t,r in rows:
            ring=[]
            for j in range(sides):
                a=j*TAU/sides+phase
                x=r*cos(a)
                z=r*sin(a)
                u={'x':(t,x,z),'y':(x,t,z),'z':(x,z,t)}[axis]
                ring.append(tuple(a+b for a,b in zip(u,p)))
            rings.append(ring)
        self.solid(rings,c)

    def jewel(self,p,r,h,c='317CD4'):
        self.tube('6B4031',p,[(-.025,r*.87),(0,r*1.12)],4,'z')
        self.tube(GOLD,p,[(-.002,r*1.09),(.012,r*1.12),(.025,r*.87)],4,'z')
        self.tube(c,p,[(.023,r*.78),(.03,r*.78),(.03+h,r*.39)],4,'z')

    def buckle(self,x,y,z,w,h):
        for s in (-1,1):
            self.box(GOLD,x+s*w,y,z,.009,h+.004,.012,.005)
            self.box(GOLD,x,y+s*h,z,w,.009,.012,.005)
        self.box('D08A4E',x+w*.57,y,z+.01,w*.61,.006,.007,.003)

    def shield(self):
        self.part('Bouclier')
        p=(0,.015,0)
        def disc(col,*rows):
            self.tube(col,p,rows,36,'z')
        # La tranche est visible dans les vues de jeu en plongée.
        disc(HIDE,(.07,.375),(.086,.412),(.131,.412))
        disc(BRASS,(.075,.382),(.083,.415),(.14,.418),(.155,.401))
        disc(GOLD,(.129,.419),(.153,.416),(.166,.402))
        disc(LIGHT,(.165,.402),(.168,.393))
        disc(GOLD,(.168,.394),(.1685,.364),(.163,.353))
        disc(SHADE,(.162,.364),(.172,.353))
        disc(NAVY,(.172,.352),(.18,.339),(.195,.294),(.208,.248),(.218,.194),(.228,.11),(.233,.04))
        disc(BRASS,(.205,.132),(.243,.135),(.258,.116))
        disc(GOLD,(.242,.123),(.263,.114),(.27,.094))
        disc(SHADE,(.264,.094),(.271,.088))
        self.tube('4687CF',p,[(.269,.083),(.293,.063),(.30,.044)],10,'z')
        self.tube('2A1C26',p,[(.066,.242),(.07,.258)],18,'z')
        self.lock(HIDE,[(0,-.106,0,.026),(0,.105,0,.026)],1)
        for s in (-1,1):
            self.lock(BRASS,[(0,s*.096,0,.032),(0,s*.096,.086,.029)],1,(0,1,0))
        for j in range(8):
            a=TAU*(j+.5)/8
            x,y=.381*cos(a),.381*sin(a)+p[1]
            self.tube('9C542F',(x,y,0),[(.164,.02),(.172,.018)],8,'z')
            self.tube('F0B55F',(x,y,0),[(.171,.017),(.182,.013),(.186,.007)],8,'z')
        for j in range(4):
            a=j*pi/2
            rings=[]
            for r,w,z,h in [(.072,.093,.22,.038),(.134,.063,.217,.045),
                            (.175,.045,.217,.034),(.337,.002,.181,.007)]:
                rings.append([(r*cos(a)-x*sin(a),p[1]+r*sin(a)+x*cos(a),t)
                              for x,t in [(-w,z-.01),(-w,z+.004),(0,z+h),(w,z+.004),(w,z-.01)]])
            self.solid(rings,GOLD)
        for x,y in [(-.22,-.13),(-.19,-.17),(.185,.22)]:
            z=.238-.40*(x*x+(y-.015)**2)
            self.plate('7185AF',[(x,y,z),(x+.009,y-.003,z+.001),(x+.033,y-.047,z+.003)],.005)

    def hammer(self):
        self.part('Marteau')
        self.tube(HIDE,(0,0,0),[(-.453,.046),(-.318,.05),(-.18,.047),(.19,.049)],10)
        for i in range(-3,4):
            y=i*.044
            self.tube('875039',(0,0,0),[(y-.022,.049),(y+.013,.05),(y+.021,.045)],10)
        for i in (-1,1):
            self.tube(GOLD,(0,0,0),[(.17*i-.015,.054),(.17*i+.015,.054)],10)
        self.tube(BRASS,(0,0,0),[(.183,.058),(.208,.055),(.217,.044)],10)
        self.tube(GOLD,(0,0,0),[(.192,.06),(.204,.059),(.212,.054)],10)
        self.tube('6C402D',(0,0,0),[(.211,.051),(.221,.041),(.223,.028)],10)
        center=(0,-.413,0)
        def head(col,*rows):
            self.tube(col,center,rows,8,'x',pi/8)
        head(NAVY,(-.218,.133),(-.154,.154),(.154,.154),(.218,.133))
        for s in (-1,1):
            head(BRASS,(s*.104,.159),(s*.163,.159))
            head(GOLD,(s*.108,.161),(s*.12,.174),(s*.149,.174),(s*.159,.16))
            head(STEEL,(s*.16,.153),(s*.201,.168),(s*.232,.171))
            head('B5B9CF',(s*.23,.171),(s*.247,.151))
            head('667193',(s*.246,.148),(s*.248,.132))
            self.tube('FBC372',(.135*s,-.413,0),[(.157,.015),(.17,.012)],8,'z')
        for x in (-.18,.18):
            self.tube('E3C38E',(x,-.413,0),[(.148,.015),(.161,.012)],8,'z')
        self.jewel((0,-.411,.147),.057,.016)
        self.tube(STEEL,(0,0,0),[(-.571,.047),(-.552,.074)],8)

    def bow(self):
        self.part('Arc')
        self.tube(HIDE,(0,0,0),[(-.15,.036),(.15,.036)],10)
        for j in range(-3,4):
            self.tube('834028',(0,0,0),[(j*.034-.014,.036),(j*.034+.013,.039)],10)
        # Faisceau laminé. Les encoches utilisent les coordonnées NOCK du rig.
        for s in (-1,1):
            rows=[(.105,0,.036),(.158,.021,.047),(.202,.037,.052),(.259,.037,.04),
                  (.338,-.009,.032),(.434,-.093,.027),(.529,-.178,.022),(.596,-.223,.022),
                  (.632,-.226,.022),(.662,-.202,.013),(.676,-.179,.004)]
            def stave(c,rows,shift,k):
                rings=[]
                for y,z,r in rows:
                    rings.append([(r*x*k,s*y,z+r*(offset*k+shift)) for x,offset in
                                  [(-.79,-.56),(-.51,-1),(.51,-1),(.79,-.56),(.79,.56),(.51,1),(-.51,1),(-.79,.56)]])
                self.solid(rings,c,True)
            stave('703122',rows,0,1)
            stave('B76A34',rows[1:-2],.8,.33)
            stave(GOLD,rows[:3],0,1.14)
            stave('C88440',rows[-4:],0,1.25)
            self.tube(GOLD,(0,0,0),[(s*.107,.048),(s*.132,.047)],10)
            # Une pierre taillée sur chaque face du renfort.
            for face in (-1,1):
                p=(0,s*.196,.041)
                self.tube(BRASS,p,[(face*.021,.064),(face*.044,.058)],4,'x')
                self.tube(GOLD,p,[(face*.044,.058),(face*.054,.048)],4,'x')
                self.tube('ED681C',p,[(face*.054,.039),(face*.072,.012)],4,'x')

    def quiver(self):
        self.part('Carquois')
        L=self.lock
        L('522C26',[(.005,1.025,-.199,.075),(.332,1.584,-.241,.107)],1,n=12)
        L(EDGE,[(.296,1.522,-.235,.11),(.344,1.603,-.244,.113)],1,n=12)
        L(BRASS,[(.328,1.576,-.242,.115),(.342,1.6,-.243,.115)],1,n=12)
        for i in range(4):
            x=.425+.05*i
            y=[1.86,1.917,1.886,1.844][i]
            z=-.242-.034*(i%2)
            L('A46635',[(.278+.036*i,1.51,z,.01),(x,y,z,.009)],1,n=6)
            for s in (-1,1):
                self.plate('E6B577' if i%2 else 'F7D6A0',
                  [(x-.074,y-.135,z),(x-.066+.035*s,y-.113-.019*s,z),
                   (x-.012+.035*s,y-.012-.019*s,z),(x-.014,y-.025,z)],.009)

    def shoulder(self):
        self.part('Spalliere')
        r=.157 if self.hunt else .229
        def shell(col,rows):
            rings=[]
            for t,w in rows:
                ring=[]
                for i in range(20):
                    a=i*TAU/20
                    fold=.175*abs(cos(a))-.12*max(sin(a),0)**8
                    ring.append((r*cos(a)*w,r*(t+max(0,1-t)*fold),r*sin(a)*w*1.03))
                rings.append(ring)
            self.solid(rings,col,True)
        shell('422630',[(-.5,.953),(-.38,1.025),(-.3,1.012)])
        shell('804331' if self.hunt else NAVY,[(-.354,1.055),(-.135,1.066),(.22,1.014),
                                            (.51,.862),(.74,.672),(.88,.464),(.963,.214),(.98,.035)])
        shell(BRASS,[(-.41,1.069),(-.36,1.122),(-.212,1.103)])
        shell(GOLD,[(-.37,1.127),(-.246,1.121),(-.195,1.076)])
        shell('FFD080',[(-.222,1.102),(-.193,1.079)])
        for s in (-1,1):
            x=s*r*.66
            self.tube(BRASS,(x,-r*.09,0),[(r*.71,r*.166),(r*.887,r*.154)],10,'z')
            self.tube(GOLD,(x,-r*.09,0),[(r*.884,r*.128),(r*.944,r*.1)],10,'z')
            self.tube('FFD38B',(x,-r*.09,0),[(r*.942,r*.088),(r*.958,r*.053)],8,'z')
            if self.hunt:
                self.tube(BRASS,(x*.52,r*.05,0),[(r*.954,r*.095),(r*1.05,r*.074)],8,'z')
                self.tube(GOLD,(x*.52,r*.05,0),[(r*1.048,r*.07),(r*1.076,r*.054)],8,'z')

    def cuirass(self):
        self.part('Cuirasse')
        def shell(c,rows):
            rings=[]
            for y,w,d,fold in rows:
                ring=[]
                for j in range(24):
                    a=j*TAU/24
                    front=max(sin(a),0)
                    ring.append((w*cos(a),y+fold*(1-abs(cos(a)))*front,d*sin(a)+.008*front))
                rings.append(ring)
            self.solid(rings,c,True)
        if self.hunt:
            shell('405637',[(1.063,.179,.153,0),(1.142,.177,.153,0),(1.26,.205,.168,0),
                            (1.373,.234,.188,0),(1.452,.236,.166,0),(1.514,.169,.125,0)])
            shell('2B3828',[(1.363,.241,.193,-.16),(1.424,.247,.192,-.138)])
            shell('718147',[(1.418,.245,.192,-.125),(1.463,.236,.18,-.038),
                            (1.526,.174,.144,0)])
            for y in [1.378,1.416]:
                shell(GOLD,[(y,.247,.195,-.148),(y+.013,.248,.197,-.148)])
            # Pointe du foulard rabattue par-dessus le haut du gilet.
            self.plate('98312A',[(-.155,1.519,.132),(-.058,1.502,.205),(.124,1.453,.184),
                        (.053,1.337,.218),(-.073,1.428,.202)],.028)
            self.plate('C13D32',[(-.14,1.534,.149),(-.061,1.503,.206),(.126,1.466,.182),
                        (.103,1.408,.214),(.023,1.429,.228)],.018)
            # Bandoulière tendue entre le carquois et le flanc opposé.
            rows=[(-.157,1.123,-.13),(-.211,1.126,-.035),(-.216,1.154,.057),(-.166,1.181,.144),(-.116,1.206,.184),(-.042,1.244,.216),
                  (.056,1.32,.219),(.163,1.431,.161),(.181,1.503,.062),(.186,1.531,-.04)]
            self.solid([[(x+i,y-i,z+t) for i,t in
                         [(-.023,-.007),(-.028,.002),(-.024,.012),
                          (.024,.012),(.028,.002),(.023,-.007)]] for x,y,z in rows],HIDE)
            self.lock(EDGE,[(x+.023,y-.023,z+.013,.0035) for x,y,z in rows],.76)
            self.tube(GOLD,(-.094,1.221,.205),[(-.013,.011),(.009,.009)],8,'z')
            return
        shell('263463',[(1.104,.289,.222,0),(1.159,.318,.24,0),(1.262,.366,.258,0),
                        (1.37,.405,.277,0),(1.491,.412,.246,0),(1.571,.28,.181,0)])
        shell(BLUE,[(1.418,.414,.277,-.176),(1.476,.422,.279,-.08),(1.539,.382,.249,-.023),
                    (1.593,.294,.209,0),(1.611,.15,.152,0)])
        shell('492D25',[(1.375,.412,.282,-.177),(1.427,.427,.291,-.177)])
        shell(GOLD,[(1.39,.419,.289,-.177),(1.405,.427,.296,-.177),(1.445,.429,.293,-.177)])
        shell('FFD486',[(1.439,.43,.294,-.177),(1.449,.429,.294,-.177)])
        self.jewel((0,1.294,.317),.069,.016)

    def tabard(self):
        self.part('Ceinture')
        # Pans coupés en biais, avec passepoil de tissu et doublure sombre.
        def flap(color,rows):
            def section(t,extra):
                out=[]
                for x,z,X,y,Z in rows:
                    out.append((x+(X-x)*t,1.01+t*(y-1.01),z+(Z-z)*t+extra))
                return out
            def band(c,a,b,e,d):
                self.solid([section(a,e)+section(a,e-d)[::-1],
                            section(b,e)+section(b,e-d)[::-1]],c)
            band(color,0,1,0,.027)
            band(GOLD,.776,.893,.003,.008)
        if self.hunt:
            flap('58713D',[(-.19,.062,-.248,.806,.081),(-.141,.135,-.164,.832,.178),
                          (-.034,.171,-.061,.879,.203),(.075,.163,.104,.99,.164)])
            flap('37482C',[(.053,.154,.094,.979,.174),(.106,.133,.182,.786,.148),
                           (.174,.083,.237,.859,.094)])
            # Sacoche à soufflet rapporté, angles chanfreinés et rabat.
            self.box('412522',-.229,.913,.167,.11,.115,.065,.028)
            self.box('75402C',-.229,.924,.19,.107,.112,.058,.025)
            self.plate('995336',[(-.329,1.024,.248),(-.108,1.024,.248),(-.108,.943,.26),
                                  (-.176,.915,.268),(-.314,.93,.268)],.039)
            for i in range(5):
                x=-.296+.034*i
                self.lock('DA9060',[(x,.953,.265,.0024),(x+.017,.951,.267,.0024)],.68,n=5)
            self.box('4D241C',-.199,.925,.272,.032,.048,.009)
            self.box(GOLD,-.199,.941,.289,.036,.027,.014,.006)
            self.tube('7E4423',(-.199,.938,.299),[(0,.009),(.01,.007)],8,'z')
        else:
            for i in [-1,1]:
                flap('36497C',[(i*.094,.217,i*.133,.858,.266),(i*.197,.192,i*.246,.844,.234),
                               (i*.274,.119,i*.368,.82,.133),(i*.289,.028,i*.391,.768,.031)])
            flap(BLUE,[(-.095,.223,-.19,.824,.263),(-.066,.242,-.084,.737,.299),
                       (.018,.242,.029,.786,.293),(.103,.227,.098,.892,.269)])
            for i in [-1,1]:
                x=i*.196
                self.box('8A4931',x,1.05,.22,.022,.079,.022)
                self.box(BRASS,x,.994,.246,.022,.008,.014)
                self.tube(GOLD,(x,1.079,.246),[(0,.012),(.009,.009)],7,'z')
            for x in [-.139,-.103,.12]:
                self.tube('341622',(x,1.052,.273-1.09*x*x),[(-.013,.011),(.009,.008)],8,'z')

    def build(self):
        self.shoulder()
        if self.hunt:
            self.bow()
            self.quiver()
        else:
            self.shield()
            self.hammer()
        self.cuirass()
        self.tabard()
