"""Portraits de la seconde série. Même repère, yeux mobiles et pigments que le duo."""
from math import cos, sin, exp
from duo_portrait import Portrait, TAU


class HeroPortrait(Portrait):
    # Menton, angle mandibulaire, largeur des pommettes et des tempes.
    JAW = {
        "Assassin": (.056, .161, .238, .266),
        "Heal":     (.046, .148, .239, .260),
        "Mage":     (.093, .190, .258, .277),
        "Sylvain":  (.060, .166, .251, .265),
    }

    def __init__(self, hero, pigments, part, solid):
        super().__init__(hero == "Heal", part, solid)
        self.hero = hero
        self.skin, self.ear, self.tip, self.dark = pigments[:4]
        chin, jaw, cheek, temple = self.JAW[hero]
        self.rows = [
            (1.580,chin*.52,.043,.125), (1.591,chin,.069,.118),
            (1.607,chin+.042,.092,.104), (1.643,jaw,.143,.066),
            (1.677,jaw+.039,.175,.044), (1.710,cheek-.014,.203,.022),
            (1.739,cheek,.214,.015), (1.762,cheek+.009,.224,.010),
            (1.787,temple-.009,.225,.009), (1.819,temple-.004,.227,.006),
            (1.848,temple,.231,.004), (1.873,temple+.001,.238,.003),
            (1.91,.276,.242,0), (1.968,.281,.244,-.003),
            (2.062,.236,.215,-.008), (2.14,.135,.126,-.013), (2.165,.033,.036,-.012)
        ]

    @staticmethod
    def paint(mesh, skin, tip, rgb):
        """Fondre l'arête dans le teint, garder la lumière sur les pommettes."""
        col = mesh.color_attributes['Color'].data
        skin, tip = rgb(skin), rgb(tip)
        for loop in mesh.loops:
            x,d,y = mesh.vertices[loop.vertex_index].co
            if d>-.08 or not 1.65<y<1.83:
                continue
            c = col[loop.index].color
            if max(abs(c[k]-tip[k]) for k in range(3))<.006:
                blend = min(.99,.33+max(0,y-1.742)*13.)
                light = exp(-(x/.019)**2-((y-1.747)/.009)**2)
                col[loop.index].color = tuple((1-blend)*c[k]+blend*skin[k]+.13*light for k in range(3))+(1.,)
            elif max(abs(c[k]-skin[k]) for k in range(3))<.006:
                cheek = exp(-((abs(x)-.137)/.072)**2-((y-1.731)/.036)**2)
                col[loop.index].color = (c[0]+.095*cheek,c[1]*(1-.23*cheek),c[2]*(1-.15*cheek),1.)

    def face(self):
        self.part("Visage")
        rings = []
        # Plus de points sur l'avant où les plans du visage portent les pigments.
        angles = [TAU*i/64 for i in range(32)] + [TAU*i/32 for i in range(16,32)]
        for y,w,d,z in self.rows:
            ring = []
            for t in angles:
                x = w*cos(t)
                ring.append((x, y, self.z(x,y) if sin(t)>.0001 else z+d*sin(t)))
            rings.append(ring)
        self.solid(rings,self.skin,True)
        for s in (-1,1):
            self.ears(s)
            self.eyes(s)
            self.part("Visage")
            self.expression(s)
        self.nose()
        self.mouth()

    def ears(self,s):
        if self.hero in ("Assassin","Mage"):
            self.oval(self.skin,(s*.264,1.785,-.010),(.065,.081,.05),11)
            self.oval(self.ear,(s*.276,1.791,.022),(.041,.052,.022),9)
            self.lock(self.skin,[(s*.305,1.801,.036,.002),(s*.285,1.816,.044,.009),
                                 (s*.261,1.789,.044,.012),(s*.277,1.76,.045,.001)])
            return
        # Coquille en creux, sans lobe humain rapporté sur l'oreille effilée.
        path = ([(.211,1.783,-.019,.05),(.265,1.771,.001,.064),(.334,1.795,-.019,.047),
                 (.409,1.827,-.067,.026),(.494,1.869,-.142,.001)] if self.hunt else
                [(.213,1.769,-.029,.037),(.285,1.785,-.012,.077),(.391,1.832,-.028,.06),
                 (.498,1.915,-.065,.034),(.573,2.008,-.142,.001)])
        # Plis de l'hélix et conque suivent la même section sans se croiser.
        def shell(sections, pigment):
            self.solid([[(x*s,y+u*w,d+v*w) for u,v in sections] for x,y,d,w in path],pigment,True)
        shell([(-1,0),(-.83,.41),(-.63,.65),(-.54,.61),(-.47,.34),
               (.46,.34),(.57,.72),(.76,.67),(1,0),(.45,-.58),(-.51,-.47)],self.skin)
        shell([(-.54,.41),(-.38,.46),(.35,.47),(.55,.54),(.36,.19),(-.43,.17)],self.ear)
        shell([(-.48,.46),(-.34,.53),(-.23,.48),(-.43,.4)],'FFC89C' if self.hunt else 'EC914B')

    # Tracer chaque paupière selon la personnalité du héros. Les deux côtés
    # partagent la même courbure, mais pas la même hauteur de sourcil.
    EYES = {
        "Assassin": ([805,810,818,828,837,846,852,856,859,864],
                     [804,795,789,787,788,792,801,815,835,863],.111,.818,.032,.035),
        "Heal":     ([803,829,847,859,866,867,863,855,845,839],
                     [802,784,773,769,770,775,783,795,815,838],.113,.817,.041,.046),
        "Mage":     ([802,810,819,829,837,843,848,850,848,846],
                     [801,790,784,783,785,788,796,809,826,845],.111,.816,.033,.035),
        "Sylvain":  ([801,821,837,849,855,859,862,864,865,869],
                     [800,786,778,776,777,782,792,810,833,868],.109,.819,.039,.043)
    }

    def eyes(self,s):
        self.part("Regard")
        up,low,x0,y0,rx,ry = self.EYES[self.hero]
        xs = [.039,.054,.074,.096,.119,.142,.162,.179,.192,.204]
        offset = .004 if s<0 and self.hero in ('Sylvain','Assassin') else 0
        shape = [(x,1+y*.001+offset,1+v*.001+offset) for x,y,v in zip(xs,up,low)]
        upper = [(s*x,y) for x,y,v in shape]
        lower = [(s*x,v) for x,y,v in shape]
        def surface(x,y):
            return .249-1.79*x*x-.042*(y-1.81)
        color = {
            'Assassin':('32132D','53217F','9651E1','E3ADFF','1A1028'),
            'Heal':('263337','074F5E','00988B','63FADC','112332'),
            'Mage':('302145','423295','735BEE','9FD8FF','201333'),
            'Sylvain':('352C19','325631','66982A','D8FC61','201D1F')
        }[self.hero]
        y=upper[-1][1]
        wing=[(s*.216,y+.003,.007),(s*.235,y+(.026 if self.hunt else .014),.0004)]
        lin=self.cornea(shape,upper,lower,surface,s*x0-.004,1+y0+offset,rx,ry,color,wing,self.hunt or self.hero=="Assassin")
        if self.hunt:
            lin('47202D',[(s*.156,y+.022,.004),(s*.184,y+.024,.008),(s*.218,y+.045,.0007)],.017)
        # Repli coloré de la paupière supérieure.
        self.part('Visage')
        self.line(self.ear,[(s*xs[i],upper[i][1]+.025,w) for i,w in [(1,.0005),(3,.003),(5,.004),(7,.0025),(9,.0004)]],.006)

    def expression(self,s):
        if self.hero=='Mage':
            self.line('BBAFC4',[(s*x,y,r) for x,y,r in [
                (.019,1.865,.007),(.044,1.876,.027),(.109,1.898,.034),
                (.171,1.913,.028),(.219,1.928,.014),(.257,1.966,.001)]],.031,.72)
            self.line('FAE9EA',[(s*.03,1.876,.001),(s*.085,1.907,.015),(s*.158,1.925,.013),
                                 (s*.216,1.938,.009),(s*.261,1.969,.001)],.05,.75)
            self.line('AA6665',[(s*.112,1.77,.001),(s*.161,1.768,.004),(s*.202,1.78,.002),(s*.221,1.797,.0005)],.005)
            self.line('BD817A',[(s*.017,1.884,.001),(s*.011,1.907,.003),(s*.024,1.931,.001)],.005)
            return
        if self.hero=='Assassin':
            rise = .038 if s<0 else 0
            brow=[(.025,1.842,.004),(.048,1.852,.019),(.092,1.874+rise*.6,.021),
                  (.167,1.908+rise,.014),(.206,1.905+rise*.8,.007),(.231,1.89+rise*.4,.001)]
            if s<0:
                self.line('8D536F',[(-.192,1.91,.001),(-.178,1.883,.006),(-.168,1.867,.001)],.013)
                self.line('864363',[(-.155,1.792,.002),(-.137,1.754,.006),(-.112,1.704,.0003)],.007)
                self.line('FFE1CF',[(-.147,1.778,.0005),(-.133,1.747,.0025),(-.112,1.708,.0003)],.008)
        elif self.hunt:
            brow=[(.036,1.913,.003),(.067,1.926,.011),(.112,1.936,.013),
                  (.157,1.935,.011),(.183,1.926,.006),(.204,1.912,.001)]
        else:
            rise=.028 if s<0 else 0
            brow=[(.028,1.865+rise,.003),(.064,1.878+rise,.021),(.121,1.906+rise,.021),
                  (.177,1.928+rise*.5,.014),(.202,1.924,.007),(.237,1.907,.001)]
        self.line('8C4124' if self.hunt else self.dark,[(s*x,y,r) for x,y,r in brow],.019,.68)
        if self.hunt or self.hero=='Sylvain':
            for x,y,r in [(.071,1.754,.0025),(.103,1.747,.0043),(.126,1.757,.0031),
                          (.145,1.744,.0031),(.169,1.752,.004),(.186,1.746,.0022)]:
                self.spot('D87956' if self.hunt else 'A3552F',s*x,y+s*.003,r,.0027)

    def nose(self):
        # Arête large à sa base, ailes séparées et plan d'ombre sous la pointe.
        width,depth,y = {'Assassin':(.034,.283,1.741),'Heal':(.028,.274,1.735),
                         'Mage':(.055,.316,1.744),'Sylvain':(.035,.279,1.744)}[self.hero]
        rows=[]
        for dy,scale,f in [(.096,.29,.05),(.055,.48,.21),(.025,.71,.64),(.009,.98,.98),
                           (0,1,1),(-.009,.8,.67),(-.015,.43,.01)]:
            w=scale*width
            z=self.z(w,y+dy)-.006
            rows.append([(x*w,y+dy-(.005 if dy<=0 else 0)*(1-abs(x)),z+(depth-z)*f*t)
                         for x,t in [(-1,-.2),(-1,.16),(-.74,.71),(-.33,.96),(.29,.98),(.77,.68),(1,.14),(1,-.2)]])
        self.solid(rows,self.tip,True)
        for s in [-1,1]:
            self.oval('91443C' if self.hero!='Assassin' else '804461',
                      (s*width*.66,y-.009,self.z(0,y)+.52*(depth-self.z(0,y))),
                      (.16*width,.0026,.003),6)

    def mouth(self):
        if self.hero=='Mage':
            self.line('652F3C',[(-.083,1.662,.001),(-.05,1.675,.004),(0,1.676,.005),
                                (.044,1.674,.004),(.089,1.663,.001)],.012)
            self.beard()
            return
        path={
            'Assassin':[(-.087,1.701),(-.071,1.695),(-.047,1.687),(-.011,1.681),(.034,1.682),(.065,1.683),(.078,1.682)],
            'Sylvain':[(-.095,1.714),(-.083,1.699),(-.058,1.686),(-.014,1.677),(.029,1.679),(.068,1.69),(.088,1.705)],
            'Heal':[(-.074,1.695),(-.057,1.684),(-.029,1.678),(.002,1.675),(.028,1.677),(.059,1.687),(.071,1.696)]
        }[self.hero]
        if self.hero=='Sylvain':
            self.line('7A3328',[(-.077,1.696,.001),(-.043,1.681,.01),(-.006,1.677,.014),
                                (.036,1.68,.012),(.073,1.694,.001)],.009)
            self.line('FFF1CD',[(-.072,1.693,.001),(-.032,1.682,.006),(.007,1.68,.006),
                                (.044,1.686,.004),(.066,1.693,.001)],.015)
        else:
            self.line('D76354' if self.hunt else '985574',
                      [(-.041,1.675,.001),(-.012,1.67,.008),(.014,1.669,.007),(.047,1.676,.001)],.007)
            self.line('FFC0A1' if self.hunt else 'EEB9C9',
                      [(-.024,1.668,.0006),(-.004,1.666,.0024),(.017,1.667,.0007)],.013)
        self.line('78302F' if self.hunt else '522032',
                  [(x,y,r) for (x,y),r in zip(path,[.0007,.003,.004,.0045,.004,.003,.0004])],.013)
        if not self.hunt:
            x,y=path[0]
            self.line('924A47' if self.hero=='Sylvain' else '8D5267',
                      [(x-.002,y-.01,.0005),(x,y,.003),(x+.012,y+.005,.0004)],.006)

    def beard(self):
        for s in (-1,1):
            self.lock('B9ABC0',[(s*.224,1.815,.093,.017),(s*.218,1.746,.112,.038),
                                 (s*.203,1.685,.123,.027),(s*.171,1.65,.139,.001)])
            self.lock('C5B9CF',[(s*.007,1.712,.231,.016),(s*.054,1.704,.247,.026),
                                 (s*.113,1.686,.232,.029),(s*.17,1.69,.2,.018),(s*.208,1.722,.174,.001)])
            self.lock('F9E9DF',[(s*.018,1.719,.25,.003),(s*.068,1.711,.266,.013),
                                 (s*.127,1.692,.25,.012),(s*.169,1.695,.219,.006),(s*.20,1.715,.19,.001)])
            self.lock('A994B2',[(s*.03,1.644,.18,.034),(s*.069,1.61,.175,.046),
                                 (s*.074,1.568,.194,.033),(s*.042,1.51,.19,.001)])
        self.lock('EBDDE2',[(0,1.652,.192,.029),(-.009,1.601,.219,.057),
                             (.014,1.526,.221,.044),(-.018,1.448,.193,.001)],.86)
        self.lock('FFF2DF',[(-.011,1.643,.221,.002),(-.024,1.598,.267,.015),
                             (-.001,1.539,.262,.011),(.002,1.487,.228,.001)],.50)
