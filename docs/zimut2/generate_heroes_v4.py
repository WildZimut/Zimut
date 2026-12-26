# Blender 4.3+; generate the exact assets used by the game. Run from repository root:
# blender -b --python docs/zimut2/generate_heroes_v4.py -- --variant B --output prototype/zimut/assets/heroes
# Optional --blend-output <directory> saves the editable Blender source files.
import bpy,bmesh,math,os,sys,argparse
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import hero_atelier
from duo_hands import sculpt_hand
from duo_portrait import Portrait, finish_parts
parser=argparse.ArgumentParser()
parser.add_argument('--output',default='prototype/zimut/assets/heroes')
parser.add_argument('--blend-output')
parser.add_argument('--variant',default='base',choices=['base','A','B'])
parser.add_argument('--only',default='')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
variant=args.variant
ONLY=set(args.only.split(',')) if args.only else set()
DENSE=variant!='base'
output=Path(args.output).resolve();output.mkdir(parents=True,exist_ok=True)
blend_dir=Path(args.blend_output).resolve() if args.blend_output else None
if blend_dir:blend_dir.mkdir(parents=True,exist_ok=True)
from mathutils import Vector as V
from math import cos,sin,pi,sqrt
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
def rgb(h):
 return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in [0,2,4])
mat=bpy.data.materials.new('Pigments');mat.use_nodes=True
nodes=mat.node_tree.nodes; bs=nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.84;bs.inputs['Specular IOR Level'].default_value=.17
vc=nodes.new('ShaderNodeVertexColor');vc.layer_name='Color';mat.node_tree.links.new(vc.outputs[0],bs.inputs[0])
def part(n):
 global vs,fs,cs,ss,part_name
 part_name=n
 vs,fs,cs,ss=parts.setdefault(n,([],[],[],[]))
def solid(rings,c,smooth=False):
 n=len(rings[0]);i=len(vs)
 for r in rings:vs.extend([(x,-z,y) for x,y,z in r])
 def face(f,soft=False):fs.append(f);cs.append(rgb(c)+(1,));ss.append(soft)
 for j in range(len(rings)-1):
  for a in range(n):
   u=i+j*n+a;v=i+j*n+(a+1)%n
   face((u,v,v+n,u+n),smooth)
 face(tuple(range(i,i+n))[::-1]);face(tuple(range(len(vs)-n,len(vs))))
# Densify only curved profiles, not plates, soles, edges or hard accessories.
# Intermediate samples use a clamped cubic Hermite profile to retain the
# designed silhouette and avoid overshoot at narrow tips and seams.
def curve_value(a,b,c,d,t):
 return b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*(b-c)+d-a)))
def profile(rows,steps=None):
 if steps is None:steps=3 if DENSE else 2
 out=[]
 for i in range(len(rows)-1):
  a,b,c,d=rows[max(0,i-1)],rows[i],rows[i+1],rows[min(i+2,len(rows)-1)]
  for j in range(steps):
   t=j/steps
   out.append((b[0]+(c[0]-b[0])*t,*[max(min(b[k],c[k]),min(max(b[k],c[k]),curve_value(a[k],b[k],c[k],d[k],t))) for k in range(1,len(b))]))
 return out+[rows[-1]]
def loft(c,rows,x=0,n=12,dense=None,fold=0.0,hem=0.0):
 if dense is None:dense=part_name in ('Pourpoint','Chevelure','Bassin') or part_name.startswith(('Manche','Jambe'))
 if part_name.startswith("Botte"):n=max(n,16)
 if dense and len(rows)>2:
  rows=profile(rows);n=max(n,round(n*(2.0 if DENSE else 1.5)))
 # Fold geometry follows the garment's cross section. Asymmetrical diagonal
 # folds taper to zero at joint/neck boundaries to keep the attachment fit.
 rings=[];low=rows[0][0];high=rows[-1][0];side=-1 if x<0 else 1
 for y,w,d,z in rows:
  u=(y-low)/max(.001,high-low)
  ring=[]
  for k in range(n):
   t=2*pi*k/n
   ridge=fold*sin(pi*u)*(.58*sin(3*t+5.0*u+side*.8)+.42*cos(5*t-6*u+side*1.1))
   drape=hem*(1-u)**2*(.64*cos(t+.43)+.36*sin(3*t-.7))
   ring.append((x+(w+ridge)*cos(t),y+drape,(d+ridge)*sin(t)+z))
  rings.append(ring)
 solid(rings,c,True)
def ball(c,p,r,n=10,m=6):
 x,y,z=p;a,b,d=r
 # Small details do not need additional topology; larger areas do.
 if max(r)>.07:n=max(n,20 if DENSE else 16);m=max(m,10 if DENSE else 8)
 elif max(r)>.04:n=max(n,12 if DENSE else 10);m=max(m,6 if DENSE else 5)
 loft(c,[(y+b*sin(t),a*cos(t),d*cos(t),z) for t in [-1.52+3.04*k/m for k in range(m+1)]],x,n,False)
def sweep(c,pts,rs,depth=1,n=7,axis=(0,0,1)):
 soft=part_name in ('Meches','Queue','Visage','Chevelure','Regard')
 if soft and len(pts)>2 and isinstance(rs,list) and max(rs)>.018:
  samples=[];radii=[]
  for i in range(len(pts)-1):
   a,b,c0,d=[pts[k] for k in (max(0,i-1),i,i+1,min(i+2,len(pts)-1))]
   for j in range(2):
    t=j/2;samples.append(tuple(curve_value(a[k],b[k],c0[k],d[k],t) for k in range(3)))
    radii.append(max(.001,min(max(rs[i],rs[i+1]),max(min(rs[i],rs[i+1]),curve_value(rs[max(0,i-1)],rs[i],rs[i+1],rs[min(i+2,len(rs)-1)],t)))))
  pts=samples+[pts[-1]];rs=radii+[rs[-1]];n=max(n,10)
 ps=list(map(V,pts));rings=[]
 for i,p in enumerate(ps):
  t=(ps[min(i+1,len(ps)-1)]-ps[max(0,i-1)]).normalized();u=t.cross(V(axis))
  if u.length<.01:u=t.cross(V((0,1,0)))
  u.normalize();v=t.cross(u);r=rs[i] if type(rs)==list else rs
  rings.append([p+r*(cos(a)*u+depth*sin(a)*v) for a in [2*pi*k/n for k in range(n)]])
 solid(rings,c,soft or part_name in ('Arc','Carquois','Col','PoignetL','PoignetR'))
def box(c,x,y,z,w,h,d,b=.01):
 b=min(b,h*.4,w*.4,d*.4)
 solid([[(x+a,y+t,z+e) for a,e in [(-q+l,-r),(q-l,-r),(q,-r+l),(q,r-l),(q-l,r),(-q+l,r),(-q,r-l),(-q,-r+l)]] for t,q,r,l in [(-h,w-b,d-b,b*.3),(-h+b,w,d,b),(h-b,w,d,b),(h,w-b,d-b,b*.3)]],c)
def plate(c,pts,d=.012):
 solid([[(x,y,z-k) for x,y,z in pts] for k in [0,d]],c)
def buckle(x,y,z,w,h):
 for s in [-1,1]:
  box(gold,x+s*w,y,z,.009,h,.012,.004);box(gold,x,y+s*h,z,w,.009,.012,.004)
 box(gold,x+w*.55,y,z+.01,w*.65,.006,.007,.003)

# All dimensions are in the same character space as the V3 pair.
# shoulder, hip, head width, arm bulk, chest width, torso depth
sizes = {
 'Assassin':(.276,.122,.935,1.04,.256,.175),
 'Heal':(.237,.126,.936,.92,.212,.158),
 'Mage':(.302,.143,.980,1.10,.284,.194),
 'Sylvain':(.286,.134,.953,1.13,.263,.18)
}
# skin, ear, nose, hair shade, midtone, lit planes, top light, iris, iris glow
pigments = {
 'Assassin':'D79168 B15843 C2694D 1D1A30 332B49 514265 795A78 F47A2A FFC654',
 'Heal':'FFCAA6 DE7958 EF9071 9C522C D98938 FBBE55 FFE39B 13867A 60EDC1',
 'Mage':'EBAC86 BF6049 D37854 615A7C A4A2BE DCD7E5 FFF3DF 5055C9 9CCBFD',
 'Sylvain':'D98C54 A94932 BF603C 48212A 773529 A44B29 E07432 63952B C7F145'
}
gold='E5A55D'
leather='693425'
# Shoulder treatment mix across the roster (régulable par classe).
SHOULDERS={'Tank':'dome','Chasseur':'slope','Assassin':'slope','Heal':'dome','Mage':'slope','Sylvain':'dome'}
# Phase 4 V4 variants. Each entry: (sizes, pigments or None to keep base pigments).
VARIANTS={
 'A':{'Assassin':((.258,.118,.915,.94,.240,.164),None),
      'Heal':((.245,.128,.936,.99,.236,.174),None),
      'Mage':((.284,.136,.965,1.00,.260,.178),None),
      'Sylvain':((.276,.130,.945,1.06,.250,.176),None)},
 'B':{'Assassin':((.252,.114,.905,.95,.232,.160),'D7C1D8 BE8E9B C88C92 241A28 332B49 514265 795A78 9E6FD8 C9A3F5'),
      'Heal':((.237,.126,.936,.92,.226,.168),'FFD4B3 ED8970 EF9071 9C522C D98938 FBBE55 FFE39B 13867A 3FE0D0'),
      'Mage':((.294,.136,.955,1.04,.266,.182),'E4C6C9 C7837C D88A78 615A7C A4A2BE DCD7E5 FFF3DF 7E5BE0 B9A6FF'),
      'Sylvain':((.282,.128,.94,1.08,.254,.174),'E4AF69 C45F33 BF603C 48212A 773529 A44B29 E07432 6FA82F A3D24A')}}
if variant!='base':
 for n,(sz,pg) in VARIANTS[variant].items():
  if ONLY and n not in ONLY:continue
  sizes[n]=sz
  if pg:pigments[n]=pg
def mix(a,b,f):
 return ''.join(f'{round(int(a[i:i+2],16)*(1-f)+int(b[i:i+2],16)*f):02x}' for i in (0,2,4))

def lock(c,path,thickness=.64,axis=(0,0,1),ridge=True):
 # Each lock has a tapered diamond section, a curved centre line and two
 # broad highlight planes. Knots are (x, height, forward, half-width).
 pts=[]
 for i in range(len(path)-1):
  a,b,m,d=[path[max(0,min(i+j,len(path)-1))] for j in (-1,0,1,2)]
  for t in (0,.333,.667):
   pts.append([curve_value(*v,t) for v in zip(a,b,m,d)])
 pts.append(path[-1])
 rings=[]
 for i,p in enumerate(pts):
  center=V(p[:3]); w=max(.001,p[3])
  along=(V(pts[min(i+1,len(pts)-1)][:3])-V(pts[max(0,i-1)][:3])).normalized()
  u=along.cross(V(axis)).normalized()
  normal=u.cross(along)
  rings.append([center+w*(x*u+z*thickness*normal) for x,z in
   [(-1,0),(-.78,.53),(-.28,.97),(.1,1.03),(.74,.59),(1,0),(.68,-.68),(0,-.96),(-.71,-.63)]])
 start=len(fs);solid(rings,c,True)
 if ridge:
  for i in range(len(rings)-1):
   for j,f in ((0,.45),(1,.19),(2,.04),(4,-.17),(5,-.4),(7,-.32)):
    col=mix(c,light if f>0 else dark,abs(f))
    cs[start+i*9+j]=rgb(col)+(1,)

def face():
 part('Visage')
 w=[.197,.188,.215,.209][idx]
 rows=profile([(1.588,.041,.046,.129),(1.618,.115,.118,.089),(1.687,w,.183,.062),(1.765,.254,.224,.028),(1.857,.274,.240,.006),(1.96,.28,.242,-.003),(2.061,.233,.216,-.008),(2.14,.135,.126,-.013),(2.164,.036,.035,-.01)],3)
 loft(skin,rows,0,40,False)
 def z(x,y):
  for a,b in zip(rows,rows[1:]):
   if a[0]<=y<=b[0]:
    f=(y-a[0])/(b[0]-a[0]);w,d,o=[a[k]+(b[k]-a[k])*f for k in range(1,4)]
    return o+d*sqrt(max(.02,1-(x/w)**2))
  return .21
 def line(c,points,width,depth=.009):
  sweep(c,[(x,y,z(x,y)+depth) for x,y in points],width,.57,8)
 for s in (-1,1):
  part('Visage')
  if forest:
   lock(skin,[(s*.219,1.775,0,.056),(s*.302,1.8,-.012,.079),(s*.389,1.842,-.03,.057),(s*.479,1.904,-.075,.001)],.62,ridge=False)
   if variant=='B':
    # Longer, more expressive pointed ears for the affirmed Sylvain.
    lock(ear,[(s*.267,1.771,.04,.019),(s*.339,1.804,.032,.04),(s*.452,1.858,-.014,.03),(s*.544,1.918,-.066,.018),(s*.612,1.966,-.126,.001)],.24,ridge=False)
   else:
    lock(ear,[(s*.267,1.771,.04,.019),(s*.319,1.802,.036,.036),(s*.412,1.863,-.007,.001)],.25,ridge=False)
  else:
   ball(skin,(s*.266,1.792,-.008),(.066,.09,.056),14,9)
   if heal and variant=='B':
    # Palm-shaped ear fins swept back, plus a pearly inner fan (Marées lineage).
    lock(ear,[(s*.262,1.782,.008,.024),(s*.325,1.796,-.028,.052),(s*.418,1.826,-.078,.036),(s*.49,1.864,-.124,.001)],.2,ridge=False)
    lock(mix(ear,'FFFFFF',.5),[(s*.272,1.775,.026,.014),(s*.322,1.779,-.004,.03),(s*.396,1.8,-.048,.018),(s*.45,1.824,-.088,.001)],.16,ridge=False)
   else:
    ball(ear,(s*.282,1.789,.018),(.039,.057,.032),10,7)
    sweep(skin,[(s*.287,1.812,.049),(s*.271,1.794,.054),(s*.285,1.764,.048)],[.006,.012,.002],.68)
  part('Regard')
  # Different lid angles, corners and iris sizes. Ink and whites follow the face.
  a,b,c,d,lo,cy,rad=[
   (1.806,1.850,1.864,1.863,1.784,1.820,.036),
   (1.811,1.872,1.878,1.847,1.781,1.830,.046),
   (1.808,1.857,1.864,1.85,1.784,1.823,.039),
   (1.805,1.863,1.876,1.86,1.776,1.823,.044)][idx]
  if variant=='B':
   # Paupières tendues de l'Assassin, œil plus rond de la Soigneuse,
   # regard grave du Mage et œil en amande du Sylvain.
   shape=[(.037,a,a-.001),(.055,a+.012,lo+.012),(.073,b-.016,lo+.005),
          (.097,b-.005,lo),(.122,b,lo+.001),(.148,(b+c)*.5,lo+.005),
          (.17,c,lo+.011),(.19,c+.002,lo+.022),(.204,(c+d)*.5,lo+.035),
          (.215,d,d-.001)]
   eye=Portrait(heal,part,solid)
   top=[(s*x,y) for x,y,_ in shape]
   bot=[(s*x,y) for x,_,y in shape]
   wing=[(s*.23,d+.008,.007),(s*.247,d+(.029 if heal else .018),.0004)]
   def lens(x,y):
    return .266-1.94*x*x-.095*(y-1.80)
   palette=('321B32',mix(iris,'15102F',.46),iris,glow,'25172D')
   eye.cornea(shape,top,bot,lens,.117*s-.004,cy-.002,rad*.92,rad,palette,wing,heal or rogue)
   line(mix(ear,dark,.31),[(s*.066,b+.002),(s*.119,b+.024),(s*.174,c+.019),(s*.209,d+.024)],
        [.0005,.0029,.003,.0004],.009)
   if heal:line('47202D',[(s*.177,1.869),(s*.218,1.861),(s*.244,1.89)],[.005,.009,.001],.031)
  else:
   top=[(.044,a),(.079,b-.012),(.124,b),(.172,c),(.21,d)]
   bot=[(.044,a),(.077,lo+.01),(.124,lo),(.17,lo+.012),(.21,d)]
   for j in range(4):
    plate('FFF3DC',[(s*x,y,z(x,y)+.007) for x,y in (top[j],top[j+1],bot[j+1],bot[j])],.004)
   for color,dx,dy,r,h,dz in [('451D26',0,0,1,.99,.013),(iris,0,-.002,.86,.87,.018),(glow,0,-rad*.49,.66,.37,.022),('241727',0,.006,.47,.70,.026),('FFFEF6',-.012*s,rad*.34,.26,.25,.033),('FFEBAC',.013*s,-rad*.44,.119,.119,.035)]:
    points=[]
    for j in range(20):
     t=j*pi/10;x=.121+dx+rad*r*cos(t);y=min(b-.002,cy+dy+rad*h*sin(t))
     points.append((s*x,y,z(x,y)+dz))
    plate(color,points,.002)
   line('331520',[(s*x,y) for x,y in top+[(.246,d+(.026 if heal else .015))]],[.003,.009,.012,.016,.013,.001],.034)
   line('732F2A',[(s*x,y) for x,y in bot],[.001,.002,.003,.005,.009],.013)
   if heal:line('47202D',[(s*.174,1.864),(s*.216,1.862),(s*.239,1.884)],[.006,.009,.001],.032)
  part('Visage')
  brow=[[(.033,1.867),(.099,1.895),(.188,1.927),(.23,1.913)],
        [(.045,1.919),(.116,1.944),(.167,1.946),(.21,1.922)],
        [(.026,1.887),(.102,1.915),(.191,1.939),(.253,1.912)],
        [(.032,1.88),(.1,1.916),(.176,1.935),(.226,1.909)]][idx]
  sizes_b=[.009,.02,.014,.001] if not mage else [.012,.032,.029,.001]
  if variant=='B':
   sizes_b=[.006,.015,.011,.001] if heal else ([.013,.032,.023,.001] if mage else [.01,.021,.014,.001])
   if s>0 and (rogue or forest):brow=[(x,y+.011*(1-i/3)) for i,(x,y) in enumerate(brow)]
  lock(hi if mage else (dark if not heal else '894028'),[(s*x,y+(.014 if rogue and s<0 else 0),z(x,y)+.035,r) for (x,y),r in zip(brow,sizes_b)],.58,ridge=False)
  if heal or forest:
   for x,y in [(.104,1.748),(.143,1.742),(.168,1.76),(.196,1.748),(.122,1.763)]:
    ball('C26B48' if heal else '8D462A',(s*x,y,z(x,y)+.004),(.0045,.004,.004),6,3)
  if mage:
   line(ear,[(s*.154,1.786),(s*.185,1.775),(s*.222,1.785)],[.001,.004,.0005],.006)
  if rogue and s==1:
   line('5A3A78' if variant=='B' else '943D34',[(.189,1.797),(.159,1.748),(.147,1.706)],[.001,.008,.001])
   if variant=='B':
    line('5A3A78',[(s*.196,1.9),(s*.228,1.862),(s*.236,1.818)],[.001,.006,.001])
 nose_w=[.039,.024,.052,.033][idx]
 sweep(nose,[(0,1.856,.234),(0,1.77,.25),(0,1.745,.271),(0,1.733,.249)],[.007,nose_w*.68,nose_w,nose_w*.46],1,9)
 h=[1.698,1.707,1.677,1.715][idx]
 if variant=='B':
  # Une commissure soulignée et un plan de lèvre inférieur éclairé.
  left=h+(.008 if forest else -.004)
  right=h+(.014 if rogue else 0)
  line('712637',[(-.081,left),(-.057,1.696),(-.019,1.69),(.013,1.688),(.053,1.694),(.079,right-.006),(.086,right)],
       [.001,.0035,.004,.0045,.004,.0026,.0005],.012)
  line(mix(ear,skin,.39),[(-.052,1.683),(-.011,1.677),(.017,1.677),(.045,1.682)],[.0005,.006,.005,.001],.007)
  line(mix(skin,'FFF1DC',.64),[(-.019,1.677),(.006,1.677),(.023,1.679)],[.0004,.002,.0005],.012)
  for sign in (-1,1):
   sweep(mix(ear,dark,.26),[(sign*nose_w*.44,1.737,.27),(sign*nose_w*.73,1.741,.266),(sign*nose_w*.89,1.745,.262)],[.001,.003,.0004],.56,6)
 else:
  line('802D27',[(-.082,h),(-.039,1.693),(.016,1.69),(.062,1.697),(.093,h+.012 if rogue else h)],[.001,.005,.007,.005,.001],.011)
 if mage and variant=='B':
  for s in (-1,1):
   lock(hi,[(s*.004,1.718,.24,.009),(s*.067,1.714,.255,.028),(s*.133,1.689,.24,.025),(s*.181,1.701,.212,.018),(s*.20,1.733,.194,.001)])
   lock(hi,[(s*.213,1.816,.113,.011),(s*.222,1.752,.13,.032),(s*.213,1.691,.158,.001)])
  for s in (-1,1):
   lock(light,[(s*.017,1.716,.267,.009),(s*.073,1.716,.275,.015),(s*.129,1.69,.258,.009),(s*.173,1.697,.227,.001)],.55)
   lock(hi,[(s*.045,1.623,.172,.028),(s*.065,1.581,.184,.023),(s*.052,1.548,.196,.001)],.77)
  lock(light,[(0,1.641,.185,.033),(.008,1.584,.208,.058),(.024,1.515,.206,.037),(-.006,1.464,.198,.001)],.82)
 elif mage:
  for s in (-1,1):
   lock(hair,[(s*.21,1.78,.115,.022),(s*.216,1.69,.13,.052),(s*.157,1.609,.17,.052),(s*.082,1.53,.174,.001)])
   lock(hi,[(s*.018,1.72,.24,.011),(s*.075,1.715,.241,.031),(s*.144,1.675,.218,.026),(s*.194,1.655,.177,.001)])
   lock(hair,[(s*.091,1.667,.188,.022),(s*.086,1.583,.197,.061),(s*.067,1.499,.176,.044),(s*.097,1.427,.16,.001)])
  lock(hi,[(0,1.659,.206,.041),(-.006,1.572,.23,.076),(.023,1.452,.198,.047),(-.034,1.36,.174,.001)],.62)

def hairdo():
 part('Chevelure')
 loft(dark,[(1.732,.204,.128,-.139),(1.866,.271,.185,-.092),(1.967,.302,.250,-.033),(2.05,.286,.255,-.026),(2.164,.211,.205,-.035),(2.211,.107,.099,-.039),(2.222,.015,.022,-.042)],0,20)
 part('Meches')
 # Layered nape and temples. Vary length and contour on both sides.
 for i in range(-3,4):
  x=i*.061
  bend=[-.085,.126,.028*sin(i*1.6),-.062][idx]
  end=[1.696,1.699,1.492,1.661][idx]+.007*i*i+.034*sin(4*i+idx)
  lock(hair if i%2 else mix(hair,dark,.24),[(x*.42,2.127,-.149,.045),(x,2.004,-.255+.005*i*i,.09),(x*1.24,1.85,-.252+.007*i*i,.084),(x*1.37+bend*.42,end+.077,-.226,.051),(x*1.5+bend,end,-.268,.001)],.72,(0,0,-1))
 part('Chevelure')
 for i in range(-2,3):
  x=i*.082
  swing=[-.106,.114,.057,-.054][idx]
  lock(mix(hair,hi,.18) if i%2 else hair,[(x*.37,2.18,-.037,.048),(x*.74,2.131,-.19+.016*i*i,.095),(x,2.025,-.278+.012*i*i,.092),(x*1.19+swing*.49,1.944+.023*sin(i*2),-.298+.017*i*i,.067),(x*1.35+swing,1.834+.047*sin(i*2),-.34+.023*i*i,.001)],.82,(0,0,-1))
 part('Meches')
 for s in (-1,1):
  for i in range(2):
   part('Chevelure' if not i else 'Meches')
   lock(hair if not i else dark,[(s*.12,2.152,-.06-i*.065,.071),(s*.247,2.052-i*.052,-.057-i*.08,.108),(s*.286,1.943-i*.06,-.044-i*.08,.066),(s*.36,1.90-i*.07,-.04-i*.079,.032),(s*.417,1.938-i*.077,-.054-i*.075,.001)],.82)
  lock(hair,[(s*.199,2.06,.118,.049),(s*.251,1.944,.095,.063),(s*.24,1.825,.105,.034),(s*.229,1.753,.116,.001)],.75)
 if rogue:
  part('Chevelure')
  # Strong diagonal crest, one lock falling to the outer eye.
  lock(hair,[(.205,2.063,.004,.039),(.134,2.195,.021,.113),(-.035,2.26,.012,.097),(-.239,2.231,.04,.055),(-.357,2.275,.017,.001)],1.08)
  lock(hi,[(.175,2.047,.106,.045),(.111,2.155,.162,.09),(-.06,2.203,.163,.093),(-.234,2.155,.15,.046),(-.354,2.187,.089,.001)],.88)
  lock(hair,[(.184,2.03,.102,.018),(.117,2.125,.205,.083),(-.023,2.142,.255,.086),(-.21,2.075,.23,.069),(-.327,2.05,.162,.047),(-.437,2.112,.097,.001)],.85)
  lock(hi,[(.135,2.08,.208,.022),(.08,2.103,.253,.061),(-.031,2.044,.28,.071),(-.164,1.988,.266,.054),(-.266,1.964,.193,.036),(-.371,1.998,.132,.001)],.68)
  lock(hair,[(-.025,2.064,.263,.036),(-.141,2.01,.248,.055),(-.218,1.94,.229,.042),(-.226,1.824,.191,.001)])
  lock(hair,[(.124,2.118,.149,.046),(.213,2.077,.156,.064),(.283,2.002,.097,.046),(.379,2.009,.025,.001)])
  lock(hi,[(.138,2.098,.193,.016),(.19,2.042,.193,.048),(.235,1.983,.146,.039),(.294,1.959,.12,.001)])
  lock(light,[(.051,2.163,.223,.001),(-.079,2.167,.229,.012),(-.219,2.111,.222,.001)])
 elif heal:
  # S-wave fringe and a loose low side plait, tied with cloth.
  for s in (-1,1):
   part('Chevelure')
   lock(hi,[(s*.116,2.172,.023,.068),(s*.22,2.122,.082,.099),(s*.29,2.013,.051,.081),(s*.303,1.936,.065,.037),(s*.35,1.918,.069,.001)],.93)
   part('Meches')
   lock(hair,[(s*.208,2.02,.101,.047),(s*.26,1.926,.124,.045),(s*.245,1.813,.139,.028),(s*.271,1.712,.136,.021),(s*.237,1.649,.171,.001)])
   lock(hi,[(s*.218,1.861,-.097,.057),(s*.285,1.757,-.083,.076),(s*.316,1.682,-.04,.046),(s*.387,1.702,-.01,.001)])
  part('Chevelure')
  lock(hi,[(-.159,2.099,.084,.039),(-.068,2.203,.097,.092),(.097,2.22,.107,.087),(.236,2.146,.092,.057),(.317,2.165,.037,.001)],1)
  lock(hair,[(-.12,2.05,.201,.026),(-.01,2.144,.202,.086),(.15,2.124,.197,.082),(.248,2.042,.166,.054),(.337,2.04,.088,.001)])
  lock(hi,[(-.124,2.063,.216,.026),(-.035,2.099,.253,.069),(.088,2.035,.271,.066),(.205,1.99,.209,.052),(.318,2.025,.167,.001)],.75)
  lock(light,[(-.112,2.112,.242,.001),(.014,2.14,.271,.013),(.163,2.054,.253,.001)])
  lock(hi,[(-.105,2.107,.194,.028),(-.181,2.057,.207,.061),(-.237,1.976,.19,.054),(-.345,1.944,.114,.023),(-.402,1.985,.057,.001)])
  lock(hair,[(-.093,2.105,.206,.042),(-.112,2.043,.242,.046),(-.077,1.968,.263,.033),(-.098,1.914,.254,.001)])
  part('Queue')
  lock(hair,[(.1,1.889,-.187,.056),(.249,1.815,-.147,.107),(.368,1.732,-.079,.112),(.407,1.643,.017,.091),(.422,1.562,.061,.064)],.96)
  for j in range(5):
   x=.418+.031*sin(j*1.18);y=1.69-.085*j;r=.084-.007*j;q=1-2*(j%2)
   lock(hi if j%2 else hair,[(x+q*.016,y+.077,.021,.04),(x+q*.047,y,.055+j*.018,r),(x-q*.014,y-.068,.072+j*.018,r*.79),(x-q*.045,y-.11,.084+j*.018,.006)],.99)
  loft('187C7A',[(1.204,.049,.048,.161),(1.239,.055,.05,.16),(1.262,.048,.046,.16)],.39,12)
  lock(hi,[(.391,1.221,.161,.037),(.413,1.152,.184,.061),(.462,1.106,.198,.024),(.514,1.117,.18,.001)])
 elif mage:
  # A high swept-back widow's peak with long, flaring temple locks.
  for s in (-1,1):
   for j in range(2):
    part('Chevelure')
    lock(hair if j else hi,[(s*.036,2.052,.212-j*.1,.046),(s*.123,2.139+j*.038,.165-j*.12,.092),(s*.235,2.148,.109-j*.139,.078),(s*.347,2.122-j*.047,.06-j*.155,.048),(s*.402,2.196-j*.065,.028-j*.152,.001)],.94)
    part('Meches')
    lock(hi if j else hair,[(s*.25,1.991,.002-j*.10,.047),(s*.29,1.85,-.019-j*.11,.068),(s*.29,1.704,-.025-j*.126,.07),(s*.342,1.608-j*.052,-.015-j*.12,.059),(s*.426,1.603-j*.063,.001-j*.107,.001)],.85)
   part('Chevelure')
   lock(hi,[(s*.112,2.046,.205,.038),(s*.212,2.053,.168,.069),(s*.284,2.012,.108,.042),(s*.365,2.041,.081,.001)])
  part('Chevelure')
  lock(hair,[(-.11,2.071,.153,.016),(-.08,2.24,.084,.106),(.052,2.313,.041,.105),(.191,2.302,.02,.061),(.263,2.351,-.025,.001)],1.06)
  lock(hi,[(-.033,1.956,.254,.001),(-.068,2.065,.233,.075),(-.034,2.195,.177,.09),(.092,2.249,.134,.072),(.223,2.218,.108,.026),(.301,2.259,.041,.001)],.93)
  lock(light,[(-.041,2.012,.294,.001),(-.085,2.136,.249,.018),(-.017,2.235,.202,.023),(.056,2.272,.174,.001)])
 else:
  part('Chevelure')
  # Wide organic tufts plus a high tied plume behind the crown.
  lock(hair,[(-.139,2.141,.163,.046),(-.018,2.15,.202,.101),(.109,2.093,.234,.095),(.204,1.982,.219,.061),(.257,1.899,.163,.001)],.78)
  lock(hi,[(-.105,2.126,.177,.021),(.009,2.09,.255,.069),(.048,2.013,.278,.055),(.019,1.913,.276,.001)])
  lock(hair,[(-.009,2.174,.121,.046),(-.14,2.109,.192,.094),(-.216,2.001,.18,.062),(-.287,1.944,.139,.046),(-.371,1.961,.066,.001)])
  lock(hi,[(-.029,2.117,.194,.039),(-.105,2.07,.248,.064),(-.159,1.994,.239,.045),(-.218,1.959,.211,.001)])
  lock(hi,[(.087,2.171,.119,.044),(.212,2.117,.138,.07),(.316,2.003,.094,.048),(.363,1.944,.088,.001)])
  part('Queue')
  lock(hair,[(.081,2.071,-.149,.066),(.057,2.21,-.202,.117),(-.035,2.328,-.211,.094),(-.19,2.399,-.166,.06)],.98)
  for j,path in enumerate([
    [(-.081,2.342,-.17,.071),(-.229,2.45,-.151,.123),(-.411,2.478,-.135,.098),(-.588,2.42,-.104,.001)],
    [(-.09,2.33,-.177,.062),(-.267,2.385,-.17,.117),(-.428,2.298,-.158,.085),(-.54,2.179,-.166,.049),(-.604,2.157,-.187,.001)],
    [(-.095,2.335,-.14,.052),(-.197,2.334,-.099,.089),(-.319,2.219,-.101,.054),(-.363,2.114,-.142,.001)],
    [(-.088,2.343,-.193,.046),(-.118,2.481,-.173,.086),(-.24,2.584,-.189,.05),(-.383,2.623,-.15,.001)]]):
   lock([hi,hair,hi,hair][j],path,.93)
  sweep('33563C',[(.034,2.238,-.191),(-.055,2.343,-.18)],.117,1,16)
  sweep('B6B851',[(.012,2.267,-.19),(-.005,2.288,-.185)],.123,1,16)
 if variant=='B':
  # Mèches de contour et reflets sculptés dans le mouvement de chaque coiffure.
  part('Chevelure')
  if rogue:
   lock(hi,[(.127,2.088,.236,.008),(.025,2.134,.31,.023),(-.112,2.096,.311,.018),(-.24,2.04,.251,.001)],.44)
   lock(hair,[(.189,2.17,.105,.032),(.054,2.249,.097,.045),(-.128,2.295,.086,.036),(-.229,2.348,.031,.001)],.84)
  elif heal:
   lock(light,[(-.123,2.088,.238,.003),(-.041,2.125,.282,.016),(.065,2.074,.304,.019),(.174,2.002,.277,.001)],.55)
   lock(hi,[(.123,2.042,.231,.031),(.213,1.999,.214,.048),(.239,1.928,.157,.027),(.216,1.896,.157,.001)],.65)
  elif mage:
   lock(light,[(-.162,2.093,.239,.002),(-.094,2.146,.279,.022),(.004,2.169,.268,.028),(.065,2.247,.233,.001)],.59)
  else:
   lock(hi,[(-.182,2.067,.215,.009),(-.086,2.14,.242,.029),(.043,2.101,.281,.036),(.087,1.991,.266,.001)],.62)
  # Finer hair: extra tapered flyaway locks around the crown and nape.
  part('Meches')
  for i in range(6):
   a=-2.7+i*1.05
   dx,dy=cos(a)*.21,sin(a)*.16
   lock(mix(hair,dark,.3) if i%2 else hi,[(dx*.4,2.14,-.12,.028),(dx*.75,2.03,-.23,.042),(dx,1.92,-.3,.038),(dx*1.1,1.8+dy*.1,-.28,.028),(dx*1.16,1.71,-.24,.001)],.5,(0,0,-1),ridge=False)
  part('Chevelure')
  lock(hair,[(-.05,2.19,-.14,.03),(.04,2.22,-.17,.036),(.13,2.16,-.14,.026),(0,2.24,-.1,.001)],.45,(0,0,-1),ridge=False)

def outfit():
 part('Bassin')
 loft(pants,[(.815,hip*1.35,.094,0),(.90,hip*1.65,.123,0),(1.04,hip*1.3,.105,0)])
 part('Pourpoint')
 waist=t*[.76,.72,.84,.77][idx];hem=[.87,.82,.795,.885][idx]
 width=max(t*1.10,hip*2.08)
 if variant=='base':
  rows=[(hem,width,dep*1.13,0),(.94,width*.94,dep*1.09,0),(1.025,waist*1.055,dep*.94,0),(1.113,waist,dep*.90,0),(1.213,waist*1.045,dep*.936,0),(1.372,t*.975,dep*1.04,.008),(1.471,t,dep*.96,0),(1.53,t*.79,dep*.78,0),(1.558,.12,.099,0)]
 else:
  # Sloped shoulder line: width peaks at the deltoid (1.44) then tapers
  # gradually to the neck, instead of holding full width up to 1.471.
  rows=[(hem,width,dep*1.13,0),(.94,width*.94,dep*1.09,0),(1.025,waist*1.055,dep*.94,0),(1.113,waist,dep*.90,0),(1.213,waist*1.045,dep*.936,0),(1.35,t*.945,dep*1.03,.008),(1.44,t,dep*.97,0),(1.50,t*.80,dep*.86,.004),(1.535,t*.52,dep*.66,0),(1.558,.12,.099,0)]
 loft(cloth,rows,0,20,fold=.013 if variant!='base' else .008,hem=.028 if variant!='base' else .021)
 def front(x,y,offset=.01):
  for a,b in zip(rows,rows[1:]):
   if y<=b[0]:
    f=max(0,(y-a[0])/(b[0]-a[0]))
    w,d,o=[a[k]+(b[k]-a[k])*f for k in range(1,4)]
    return o+d*sqrt(max(.02,1-(x/w)**2))+offset
  return .11
 def flap(c,pts,off=.015):
  # Tailored strip, front and reverse bent to fit the underlying coat.
  rings=[]
  for l,r,y in pts:
   a=[(l+(r-l)*i/6,y,front(l+(r-l)*i/6,y,off)) for i in range(7)]
   rings.append(a+[(x,y,z-.016) for x,y,z in a[::-1]])
  solid(rings,c,False)
 def piping(c,xy,r=.008,off=.026):
  sweep(c,[(x,y,front(x,y,off)) for x,y in xy],r,.72,8)
 part('Col')
 loft(skin,[(1.45,.111,.094,0),(1.57,.087,.088,0),(1.701,.107,.099,.009)])
 if rogue:
  # Narrow layered cross-over jacket with a wine-coloured folded collar.
  loft('812239',[(1.438,.142,.15,0),(1.519,.223,.181,0),(1.595,.178,.161,0),(1.62,.109,.114,0)],0,19,False,fold=.012,hem=.028)
  part('Pourpoint')
  flap('A4263C',[(-.154,.128,1.52),(-.132,.159,1.46),(-.07,.139,1.41),(.017,.108,1.34),(.079,.081,1.294)],.037)
  sweep('CB3C47',[(-.206,1.544,.073),(-.124,1.498,.159),(.015,1.483,.202),(.161,1.513,.133),(.199,1.556,.07)],[.01,.035,.038,.03,.008],.49)
  part('Pourpoint')
  flap('503658',[(.137,.186,1.49),(.086,.181,1.415),(.018,.111,1.331),(-.091,.02,1.23),(-.182,-.104,1.1)])
  piping('AA6267',[(.177,1.47),(.164,1.408),(.087,1.306),(-.02,1.2),(-.131,1.1)])
  for i in range(3):
   x=.027-i*.039;y=1.301-i*.041
   piping(gold,[(x-.022,y+.023),(x+.015,y-.013)],.008,.038)
  flap('4D3453',[(-.03,.187,1.02),(.004,.218,.939),(.061,.191,.859),(.152,.155,.765)])
 elif heal:
  part('Pourpoint')
  flap('FCE1AC',[(-.143,.143,1.529),(-.099,.098,1.44),(-.074,.074,1.366),(-.004,.005,1.236)])
  for s in (-1,1):
   flap('49BBA8',[(s*.11,s*.15,1.525),(s*.074,s*.163,1.458),(s*.044,s*.116,1.37),(0,s*.034,1.231),(0,s*.005,1.201)],.027)
   piping('FFE3A0',[(s*.117,1.524),(s*.071,1.45),(s*.045,1.368),(0,1.241)],.008,.037)
   flap('22837A',[(s*.045,s*.185,1.004),(s*.068,s*.211,.919),(s*.106,s*.224,.831),(s*.169,s*.174,.742)])
  for y in [1.207,1.147]:ball(gold,(.003,y,front(0,y,.024)),(.017,.017,.01),9,5)
  part('Pourpoint')
  flap('F9DDA1',[(-.038,.033,1.01),(-.072,.061,.927),(-.102,.089,.836),(-.098,.094,.788)])
  piping('C48448',[(-.093,.817),(-.057,.81),(.01,.806),(.086,.818)],.005,.028)
 elif mage:
  loft('392962',[(1.473,.151,.134,0),(1.578,.175,.162,0),(1.62,.189,.16,-.023)],0,18,False,hem=.025)
  part('Pourpoint')
  for s in (-1,1):
   flap('443477',[(s*.113,s*.193,1.518),(s*.102,s*.233,1.421),(s*.071,s*.148,1.319),(.0,s*.052,1.18),(0,s*.017,1.1)],.021)
   piping(gold,[(s*.186,1.511),(s*.211,1.441),(s*.176,1.376),(s*.124,1.311),(s*.032,1.184)],.008,.032)
  part('Pourpoint')
  for s in [-1,1]:
   flap('493779',[(s*.003,s*.146,1.01),(s*.017,s*.182,.93),(s*.032,s*.224,.819),(s*.049,s*.197,.737),(s*.084,s*.089,.651)])
   piping('C6844C',[(s*.02,.98),(s*.025,.928),(s*.041,.838),(s*.06,.727),(s*.084,.676)],.008,.026)
  for s in (-1,1):
   piping(gold,[(s*.052,1.28),(-s*.052,1.195)],.009,.035)
 else:
  part('Pourpoint')
  flap(skin,[(-.129,.119,1.54),(-.071,.09,1.432),(-.018,.032,1.337),(-.011,-.008,1.31)])
  flap('A64C1D',[(.105,.149,1.533),(.065,.127,1.447),(-.016,.057,1.326),(-.115,-.047,1.215),(-.202,-.158,1.115)],.023)
  piping('FDC451',[(.136,1.523),(.092,1.435),(.019,1.327),(-.086,1.209),(-.178,1.11)],.008,.035)
  part('Pourpoint')
  flap('E99626',[(-.063,.161,1.007),(-.07,.183,.925),(-.065,.149,.821),(-.029,.11,.744),(.079,.081,.701)])
  for i in (0,1):
   h=.813+i*.051;piping('AD5227',[(-.049,h),(.039,h-.038),(.129,h+.007)],.007,.03)
 part('Ceinture')
 w=waist*1.12;d=dep*1.048
 loft(leather,[(.986,w,d,0),(1.001,w+.01,d+.01,0),(1.082,w-.003,d,0),(1.1,w-.014,d-.009,0)],0,20)
 buckle(-.039,1.048,d+.009,.064,.044)
 if variant=='B' and (mage or rogue):
  box('532C2A',-.192,.96,.145,.076,.085,.044,.023)
  box('86503A',-.192,.998,.184,.078,.049,.021,.015)
  box(gold,-.192,.957,.204,.014,.023,.009,.003)
 if variant=='B' and heal:
  for i in (-1,1):
   u=-.187+i*.037
   loft('39BFC1',[(1.017,.026,.026,.171),(1.061,.026,.026,.171),(1.078,.015,.015,.171)],u,8)
   loft(gold,[(1.074,.018,.018,.171),(1.088,.018,.018,.171)],u,8)
   loft('B96432',[(1.087,.012,.012,.171),(1.102,.015,.015,.171)],u,7)
 box('934827',.081,1.048,d-.002,.014,.051,.016,.005)
 for x in [.118,.149]:ball(gold,(x,1.045,d*sqrt(1-(x/w)**2)+.009),(.008,.008,.009),7,4)
 if forest or heal:
  box('683122',-.183,.949,.16,.075,.084,.043,.018)
  box('994321',-.183,.986,.204,.077,.045,.018,.012)
  box(gold,-.183,.95,.226,.012,.023,.006,.003)
 for s in (-1,1):limbs(s)

def limbs(s):
 side='L' if s<0 else 'R'
 x=s*shoulder
 def section(col,rows,n=12,fold=.0,hem=.0,scale=k):
  loft(col,[(y,w*scale,d*scale,z) for y,w,d,z in rows],x,n,fold=fold,hem=hem)
 part('Manche'+side)
 # Two shoulder treatments, mixed across the roster (deterministic, adjustable):
 # 'dome' — high rounded deltoid cap ; 'slope' — cap sits lower, the neck-to-
 # shoulder line descends visibly from the neck (trapezius read).
 if variant!='base':
  st=SHOULDERS.get(name,'dome')
  if st=='dome':
   ball('DF8421' if forest else linen,(x,1.502,-.005),(.104,.09,.106),12,8)
  else:
   ball('DF8421' if forest else linen,(x,1.462,-.006),(.098,.082,.102),12,8)
 # The soft transition is centred on the elbow shared with V3.
 section(skin,[(1.056,.054,.059,0),(1.124,.069,.07,0),(1.19,.068,.071,0),(1.265,.082,.084,.004),(1.345,.09,.092,0),(1.458,.098,.097,0),(1.514,.089,.09,0),(1.545,.043,.044,0)])
 if forest:
  section('DF8421',[(1.415,.103,.106,0),(1.475,.122,.115,0),(1.532,.096,.095,0),(1.557,.051,.062,0)],14,.009,.035)
  section('FFBD4B',[(1.402,.104,.104,0),(1.43,.123,.119,0),(1.459,.114,.11,0)],12,.004,.034)
 else:
  low=[1.298,1.245,1.18,1.38][idx]
  section(linen,[(low,.091,.092,0),(low+.058,.114,.114,0),(1.4,.109,.11,0),(1.475,.119,.114,0),(1.525,.101,.101,0),(1.563,.063,.071,0),(1.573,.018,.023,0)],14,.01,.014)
  section(trim,[(low-.019,.095,.096,0),(low-.005,.122,.124,0),(low+.045,.118,.116,0),(low+.069,.103,.105,0)],14,.004,.014)
  if mage or rogue:section(gold,[(low-.004,.124,.127,0),(low+.008,.125,.129,0)],14,0,.01)
 def cuff():
  section(skin,[(.89,.054,.055,.034),(.989,.055,.055,.023),(1.039,.061,.061,.009),(1.11,.073,.072,0),(1.16,.068,.07,0),(1.19,.044,.049,0)])
  # Narrow linen turn-back at the wrist. Glove geometry is separate.
  if not forest:
   section(trim,[(.959,.062,.064,.025),(.976,.069,.067,.021),(1.011,.068,.067,.013),(1.02,.064,.064,.012)],12,.003,.006)
 part('Poignet'+side)
 if variant=='B' and s<0 and (heal or mage):
  # Même rig pour la paume ouverte et la prise du bâton.
  part('PoignetOption')
  cuff()
  part('Poignet'+side)
 cuff()
 if variant!='B':
  # Empty hands with folded fingers, distinct thumbs and knuckles.
  ball(skin,(x,.912,.056),(.068*k,.084*k,.071*k),14,9)
  for j in range(4):
   ox=x+s*(j-1.48)*.031*k;y=.879+(j-1.0)**2*.006
   sweep(skin,[(ox,y+.059,.098*k),(ox+s*.003,y+.016,.116*k),(ox,y-.022,.104*k),(ox-s*.006,y-.031,.07*k)],[.013*k,.021*k,.02*k,.009*k],1.22,10)
  sweep(skin,[(x-s*.035*k,.95,.082*k),(x-s*.061*k,.924,.118*k),(x-s*.045*k,.892,.138*k)],[.028*k,.029*k,.018*k],1.03,12)
 part('Jambe'+side);x=s*hip
 baggy=1.37 if forest else (1.14 if mage else 1)
 section(pants,[(.356,.068,.069,0),(.42,.075,.085,0),(.469,.083*baggy,.092*baggy,.005),(.529,.076*baggy,.095*baggy,.014),(.582,.079*baggy,.091*baggy,0),(.756,.109,.113,0),(.899,.097,.103,0),(.958,.071,.074,0)],14,.01,.008)
 if forest:
  section('304D41',[(.397,.092,.098,0),(.437,.115,.118,.005),(.501,.122,.128,.006)],12,.007,.013)
 part('Botte'+side)
 if variant=='B':
  hero_atelier.boots(solid,x,k,name)
  return
 leather2='893D21' if not rogue else '572638'
 section('54262A',[(.076,.097,.136,.035),(.179,.092,.099,0),(.243,.081,.081,0),(.324,.103,.109,0),(.402,.107,.114,0)])
 section(leather2,[(.301,.116,.122,0),(.38,.13,.134,0),(.417,.109,.115,0)],14,.005,.024)
 plate(leather2,[(x-.104*k,.372,.088*k),(x+.087*k,.402,.102*k),(x+s*.021,.257,.142*k)],.034)
 section('381B21',[(.001,.113,.181,.067),(.012,.123,.194,.067),(.052,.124,.191,.067),(.063,.116,.181,.067)],18)
 section(leather2,[(.052,.122,.19,.066),(.097,.119,.185,.064),(.132,.107,.161,.054),(.163,.093,.132,.029),(.19,.084,.102,.008)],18)
 section('462123',[(.17,.102,.132,.024),(.198,.102,.122,.015),(.218,.097,.116,.009)],14)
def equipment(d):
 # The armour is a replacement garment, not just colour over the same mesh.
 # Retain only the skirt below the belt. The brigandine covers the torso.
 body,faces,colors,shading=parts['Pourpoint']
 part('ArmureOption')
 remap={}
 for f,c,sm in zip(faces,colors,shading):
  if min(body[i][2] for i in f)>1.108:continue
  for i in f:
   if i not in remap:
    remap[i]=len(vs);vs.append(body[i])
  fs.append(tuple(remap[i] for i in f));cs.append(c);ss.append(sm)
 t=d['torso']; dep=d['depth']
 width=t*[.76,.72,.84,.77][idx]
 rows=[(1.075,width*.99,dep*.98,0),(1.112,width*1.065,dep*1.04,0),(1.18,t*.91,dep*1.16,0),(1.36,t*1.04,dep*1.26,.006),(1.48,t*1.01,dep*1.14,0),(1.535,t*.76,dep*.89,0),(1.566,.113,.108,0)]
 loft('777583',rows,0,20,False)
 if variant=='B':
  # Plastron en écaille. La bordure suit la section du torse.
  for sign in (-1,1):
   edge=[]
   for row,r in zip(rows[1:6],[.0,.38,.80,.83,.68]):
    y,w,z,o=row
    edge.append((sign*w*r,y,o+z*sqrt(1-r*r)+.003))
   sweep(d['gold'],edge,[.011,.013,.014,.011,.008],.72,7)
  if heal:
   for sign in (-1,1):
    sweep('FFF0CE',[(sign*.122,1.53,.129),(sign*.085,1.49,.182),(0,1.398,.222),(-sign*.087,1.27,.189)],[.023,.022,.019,.016],.46,7)
 else:
  for sign in (-1,1):
   edge=[]
   for row,r in zip(rows[1:6],[.21,.405,.57,.60,.48]):
    y,w,z,o=row
    edge.append((sign*w*r,y,o+z*sqrt(1-r*r)+.004))
   sweep(d['gold'],edge,[.008,.011,.012,.013,.008],.72,7)
   ball(d['gold'],edge[2],(.021,.021,.015),8,4)
 # Discrete cap for a helmet: temples, nape and tails remain visible.
 part('CasqueOption')
 loft('A1A0AC',[(1.958,.299,.285,-.021),(2.020,.312,.299,-.018),(2.11,.278,.268,-.019),(2.175,.166,.167,-.019),(2.211,.065,.069,-.021)],0,20,False)
 loft('6E6372',[(1.948,.307,.297,-.018),(1.998,.316,.305,-.018)],0,20,False)
 for sign in (-1,1):
  ball(d['gold'],(sign*.214,1.977,.209),(.022,.023,.013),8,4)


def features():
 # Variant-only anatomy, added after outfit so it layers on the finished body.
 if variant=='B' and mage:
  part('Chevelure')
  for s in (-1,1):
   sweep('A969E0',[(s*.272,2.008,.07),(s*.337,2.115,.093),(s*.368,2.192,.096)],[.018,.047,.001],1,5)
 if variant=='B' and forest:
  # Two slender antler twigs above the pointed ears.
  for s in (-1,1):
   part('Meches')
   sweep('6B4A2C',[(s*.2,2.0,-.02),(s*.26,2.13,-.05),(s*.31,2.24,-.11),(s*.36,2.31,-.19)],.014,1,6)
   sweep('7E5A38',[(s*.27,2.2,-.08),(s*.33,2.28,-.14),(s*.4,2.32,-.22)],.009,1,5)

for idx,(name,dimensions) in enumerate(sizes.items()):
 if ONLY and name not in ONLY:continue
 shoulder,hip,head_w,k,t,dep=dimensions
 rogue,heal,mage,forest=[i==idx for i in range(4)]
 skin,ear,nose,dark,hair,hi,light,iris,glow=pigments[name].split()
 cloth,linen,trim,pants=[
  '332C46 574155 87364C 242138','187E7D FBE3B0 F5C373 224555',
  '61478C CCB5CB 4D396F 38314C','E39425 FCE0A9 FFBD47 395E4D'][idx].split()
 d=dict(head=head_w,torso=t,depth=dep,gold=gold)
 parts={};face();hairdo();outfit();features();equipment(d)
 bpy.ops.object.select_all(action='DESELECT')
 count=0;bcount=0
 for key,(vs,fs,cs,ss) in parts.items():
  if key.startswith(('Jambe','Botte')):
   vs=[(x+(1 if key.endswith('R') else -1)*max(0,.92-y)*.096,z,y) for x,z,y in vs]
  if key.startswith(('Manche','Poignet')):
   vs=[(x+(1 if key.endswith('R') else -1)*min(.06,max(0,1.48-y)*.105),z,y) for x,z,y in vs]
  if key in {'Visage','Chevelure','Meches','Regard','Queue','CasqueOption'}:
   vs=[(x*d['head'],z*.89,1.60+(y-1.60)*.93) for x,z,y in vs]
  if variant=='B':vs=hero_atelier.sculpt(name,key,vs)
  tags=None
  if variant=='B' and key.startswith('Poignet'):
   parts[key]=(vs,fs,cs,ss)
   part(key)
   tags=sculpt_hand(solid,vs,1 if key.endswith('R') else -1,shoulder,name)
  m=bpy.data.meshes.new(key);m.from_pydata(vs,[],fs);m.update()
  tri=sum(len(p.vertices)-2 for p in m.polygons)
  count+=tri
  if not key.endswith('Option'):bcount+=tri
  attr=m.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
  for p,c,soft in zip(m.polygons,cs,ss):
   p.use_smooth=soft
   for j in p.loop_indices:attr.data[j].color=c
  bm=bmesh.new();bm.from_mesh(m);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(m);bm.free()
  if tags:
   uv=m.uv_layers.new(name='FingerRig')
   for loop in m.loops:uv.data[loop.index].uv=tags[loop.vertex_index]
  if variant=='B':
   m.update()
   hero_atelier.paint(m,key)
  m.materials.append(mat);o=bpy.data.objects.new(key,m);S.collection.objects.link(o);o.select_set(True)
 if variant=='B':finish_parts(S)
 print('TRI %s base=%d total=%d'%(name,bcount,count))
 def export_group(path,options):
  for o in S.objects:
   o.select_set(o.name.endswith('Option')==options)
  bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_yup=True,export_vertex_color='ACTIVE',export_animations=False)
 export_group(output/(name+'Gear.glb'),True)
 export_group(output/(name+'.glb'),False)
 if blend_dir:
  for n in (key for key in parts if key.endswith('Option')):
   bpy.data.objects[n].hide_set(True);bpy.data.objects[n].hide_render=True
  bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir/(name+'.blend')),compress=True)
 for o in list(S.objects):bpy.data.objects.remove(o,do_unlink=True)
 for mesh in list(bpy.data.meshes):
  if mesh.users==0:bpy.data.meshes.remove(mesh)
