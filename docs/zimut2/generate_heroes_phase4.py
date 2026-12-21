# Blender 4.3+; generate the exact assets used by the game. Run from repository root:
# blender -b --python docs/zimut2/generate_heroes_v3.py -- --output prototype/zimut/assets/heroes
# Optional --blend-output <directory> saves the editable Blender source files.
import bpy,bmesh,math,os,sys,argparse
from pathlib import Path
parser=argparse.ArgumentParser()
parser.add_argument('--output',default='prototype/zimut/assets/heroes')
parser.add_argument('--blend-output')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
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
def profile(rows,steps=2):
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
  rows=profile(rows);n=max(n,round(n*1.5))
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
 if max(r)>.07:n=max(n,16);m=max(m,8)
 elif max(r)>.04:n=max(n,10);m=max(m,5)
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
# V3 geometry primitives above are kept identical to the validated pair.
# The new designs use the same local coordinates, surface colours, and split
# meshes. The runtime binds them to the shared HeroGlb articulated skeleton.
# Widths correspond to the explicit HeroGlb pivot table; keep them in sync.
designs = {
 'Assassin': dict(shoulder=.248,hip=.120, torso=.211, limb=.92, head=.85, skin='BC8972', shadow='975D52', hair='382C40', dark='221D2F', hi='514056', eye='D5A34A', cloth='654259', trim='9D6975', linen='54485A', pants='363143', leather='533C40', gold='B99465', style='sweep'),
 'Heal': dict(shoulder=.240,hip=.132,torso=.204,limb=.94,head=.88,skin='EFBCA0',shadow='C77E68',hair='E8D19B',dark='A98154',hi='FFF0C7',eye='5BA597',cloth='568B90',trim='84C0B5',linen='E4D8BD',pants='3C6268',leather='785542',gold='DDBA79',style='braid'),
 'Mage': dict(shoulder=.274,hip=.137,torso=.243,limb=1.02,head=.87,skin='D6AC94',shadow='AC7460',hair='9B98BA',dark='55566F',hi='BFC1D5',eye='8D91D7',cloth='62568F',trim='A191CB',linen='C4B8D3',pants='454263',leather='544350',gold='CBA76C',style='mage'),
 'Sylvain': dict(shoulder=.295,hip=.145,torso=.264,limb=1.11,head=.88,skin='C59A73',shadow='945E48',hair='755137',dark='49372C',hi='926943',eye='80AB63',cloth='617B46',trim='A5A66D',linen='C3B78F',pants='465947',leather='654830',gold='C8A56E',style='wild'),
}
sole='351F25'
def head(d):
 global gold
 skin,shadow,hair,dark,hi,eye=[d[k] for k in ('skin','shadow','hair','dark','hi','eye')]
 style=d['style']; gold=d['gold']
 # Deliberately different jaws, profiles, eye shapes and noses.
 jaw={'sweep':.132,'braid':.163,'mage':.147,'wild':.190}[style]
 brow={'sweep':1.866,'braid':1.874,'mage':1.856,'wild':1.850}[style]
 rows=profile([(1.605,.039,.061,.127),(1.643,jaw*.80,.132,.080),(1.695,jaw,.184,.055),(1.765,.218,.221,.028),(1.85,.252,.232,.006),(1.967,.253,.241,-.004),(2.065,.219,.205,-.015),(2.14,.118,.123,-.019),(2.162,.035,.042,-.015)],3)
 part('Visage');loft(skin,rows,0,36,False)
 def z(x,y):
  for a,b in zip(rows,rows[1:]):
   if a[0]<=y<=b[0]:
    f=(y-a[0])/(b[0]-a[0]);w,dep,cz=[a[k]+(b[k]-a[k])*f for k in range(1,4)]
    return cz+dep*sqrt(max(.01,1-(x/w)**2))
  return .20
 for s in [-1,1]:
  part('Visage');ball(skin,(s*.237,1.79,-.014),(.056,.076,.047))
  ball(shadow,(s*.255,1.79,.019),(.028,.044,.020),8,4)
  if style=='braid':ball(gold,(s*.253,1.721,.024),(.014,.019,.012),8,4)
  def line(c,xy,r,l=.009):
   sweep(c,[(s*x,y,z(x,y)+l) for x,y in xy],r,.58,6)
  part('Regard')
  outer=1.852 if style!='sweep' else 1.865
  top=[(.043,1.812),(.079,brow-.018),(.123,brow),(.169,brow-.003),(.203,outer)]
  bot=[(.043,1.812),(.079,1.800),(.123,1.789 if style=='braid' else 1.797),(.169,1.804),(.203,outer)]
  for i in range(4):plate('F5E9D7',[(s*x,y,z(x,y)+.007) for x,y in [top[i],top[i+1],bot[i+1],bot[i]]],.005)
  for col,dx,dy,w,h,depth in [('493A3D',0,0,.039,.034,.014),(eye,0,-.002,.032,.029,.019),('231F2E',0,.003,.018,.024,.025),('FFF0D7',-.011*s,.014,.009,.009,.033)]:
   cx=.121+dx;cy=1.829+dy
   plate(col,[(s*(cx+w*cos(k*pi/8)),cy+h*sin(k*pi/8),z(cx+w*cos(k*pi/8),cy+h*sin(k*pi/8))+depth) for k in range(16)],.004)
  line(dark,top+[(.225,outer+.013)],[.002,.006,.009,.011,.010,.001],.029)
  line(shadow,bot,[.001,.002,.003,.004,.006],.011)
  part('Visage')
  line(dark if style!='mage' else hair,[(.040,brow+.023),(.090,brow+.044),(.156,brow+.046),(.216,brow+.014)],[.003,.015,.013,.002],.025)
  if style=='wild':
   for tx,ty in [(.09,1.758),(.128,1.75),(.162,1.765)]:ball(shadow,(tx*s,ty,z(tx,ty)+.004),(.003,.004,.003),6,3)
  if style=='mage':line(shadow,[(.163,1.78),(.184,1.755),(.19,1.725)],[.002,.004,.001])
 width={'sweep':.031,'braid':.023,'mage':.039,'wild':.044}[style]
 sweep(shadow,[(0,1.855,.232),(0,1.777,.251),(0,1.752,.268),(0,1.741,.249)],[.007,width*.8,width,width*.45],1,7)
 sweep('8B4E49',[(x,y,z(x,y)+.008) for x,y in [(-.073,1.704),(-.035,1.696),(0,1.694),(.035,1.696),(.073,1.710 if style=='braid' else 1.702)]],[.001,.004,.006,.004,.001],.65,7)
 if style=='mage':
  # Fine goatee makes him mature without repeating the Tank's full beard.
  for s in [-1,1]:sweep(hair,[(s*.066,1.68,.183),(s*.039,1.632,.205),(0,1.575,.163)],[.016,.031,.001],.72)
 if style=='wild':
  for s in [-1,1]:sweep(dark,[(s*.182,1.749,.096),(s*.189,1.684,.084),(s*.11,1.65,.133)],[.023,.033,.001],.68)
 part('Chevelure');loft(dark,[(1.755,.214,.139,-.132),(1.906,.271,.237,-.043),(2.019,.280,.259,-.019),(2.134,.222,.205,-.02),(2.184,.084,.105,-.027)],0,16)
 part('Meches')
 # Swept front locks follow the head, not the equipment sockets.
 if style=='sweep':
  for j in range(5):
   x=-.19+j*.073
   sweep(hair if j%2 else hi,[(x-.055,2.158-j*.012,.09),(x+.004,2.13-j*.012,.19),(x+.054,2.05-j*.006,.248),(x+.078,1.994-j*.018,.239),(x+.15,1.95-j*.02,.175)],[.017,.053,.064,.043,.001],.64)
  for s in [-1,1]:
   sweep(dark,[(s*.226,2.023,.048),(s*.264,1.922,.054),(s*.23,1.793,.06)],[.048,.058,.001],.75)
 elif style=='braid':
  for s in [-1,1]:
   sweep(hair,[(0,2.154,.154),(s*.127,2.122,.234),(s*.214,2.011,.233),(s*.242,1.88,.159),(s*.258,1.767,.087)],[.024,.08,.063,.042,.001],.7)
   sweep(hi,[(s*.046,2.144,.205),(s*.147,2.101,.269),(s*.214,2.007,.267)],[.003,.014,.001],.5)
  part('Queue')
  for j in range(8):
   y=1.94-j*.064;x=.21+.022*sin(j*.8);zz=-.145+.032*j
   ball(hair if j%2 else d['hi'],(x+(.023 if j%2 else -.023),y,zz),(.057,.053,.049),9,5)
  sweep(gold,[(.2,1.464,.093),(.20,1.443,.093)],.048,1,10)
  sweep(hair,[(.20,1.44,.093),(.228,1.364,.13),(.263,1.314,.14)],[.041,.039,.001],.75)
  part('Meches')
 elif style=='mage':
  for j in range(5):
   x=-.14+j*.06
   sweep(hair if j%2 else hi,[(x+.025,2.035+.016*j,.218),(x-.032,2.133,.192),(x-.071,2.199,.035),(x-.083,2.13,-.121),(x-.062,2.045,-.207)],[.001,.046,.06,.038,.001],.69)
  for s in [-1,1]:
   sweep(hair,[(s*.19,2.078,.109),(s*.261,1.964,.088),(s*.251,1.81,.049),(s*.209,1.731,.054)],[.042,.061,.035,.001],.8)
  part('Queue')
  ball(dark,(0,1.99,-.249),(.108,.105,.1),12,7)
  sweep(hi,[(0,2.049,-.27),(.066,2.002,-.32),(.023,1.939,-.32)],[.014,.016,.001],.65)
  part('Meches')
 else:
  for j in range(5):
   x=-.19+j*.085
   sweep(hair if j%2 else hi,[(x+.045,2.145-j*.012,.11),(x+.065,2.124-j*.008,.209),(x+.043,2.036,.257),(x-.032,1.974+.011*j,.249),(x-.118,1.936+j*.011,.193)],[.013,.065,.063,.039,.001],.69)
  for s in [-1,1]:
   for j in range(2):
    sweep(hair if j else dark,[(s*.17,2.09,.075-j*.083),(s*.253,1.968,.067-j*.09),(s*.285,1.821,.015-j*.09),(s*.265,1.677,.035-j*.08),(s*.313,1.619,.07-j*.08)],[.041,.065,.057,.037,.001],.72)
 for j in range(-3,4):
  x=j*.057
  sweep(hair if j%2 else dark,[(x*.6,2.135,-.145),(x,2.009,-.248+.044*abs(j)/3),(x*1.14,1.871,-.263+.038*abs(j)/3),(x*1.2,1.759,-.23),(x*1.36,1.69+.02*abs(j),-.21)],[.037,.067,.067,.036,.001],.67)

def outfit(d):
 global gold
 shoulder,hip,t,k=d['shoulder'],d['hip'],d['torso'],d['limb']
 skin,cloth,trim,linen,pants,leather,gold=[d[q] for q in ('skin','cloth','trim','linen','pants','leather','gold')]
 style=d['style']
 part('Bassin');loft(pants,[(.817,hip*1.32,.100,0),(.901,hip*1.5,.117,0),(1.02,hip*1.34,.106,0)])
 part('Pourpoint')
 hem={'sweep':.91,'braid':.78,'mage':.75,'wild':.84}[style]
 waist=t*({'sweep':.74,'braid':.73,'mage':.84,'wild':.83}[style])
 dep=.147*k
 loft(cloth,[(hem,t*1.25,dep*1.28,0),(.945,t*1.12,dep*1.18,0),(1.08,waist,dep*.96,0),(1.205,waist*1.04,dep,0),(1.37,t,dep*1.14,.006),(1.48,t,dep*.96,0),(1.55,.125,.11,0)],0,16,fold=.012,hem=.027)
 # Design-specific folded seams and hems, in the same V3 bevelled fabric.
 for s in [-1,1]:
  plate(trim,[(s*.107,1.533,.117),(s*t*.88,1.468,dep*.86),(s*.13,1.337,dep*1.13),(s*.023,1.207,dep*1.06)],.015)
  if style in ('mage','braid'):
   plate(trim,[(s*.035,1.015,dep*1.10),(s*t*.26,1.013,dep*1.10),(s*t*.55,hem+.015,dep*1.13),(s*.042,hem+.012,dep*1.18)],.012)
  if style=='wild':
   for j in range(2):
    yy=1.345-j*.125
    plate(trim,[(s*.015,yy-.075,dep*1.19),(s*.105,yy,dep*1.06),(s*.142,yy+.045,dep*.88),(s*.047,yy+.025,dep*1.17)],.019)
 part('Col');loft(skin,[(1.46,.102,.098,0),(1.57,.083,.086,0),(1.714,.094,.1,.015)])
 if style=='sweep':
  loft(trim,[(1.465,.139,.136,0),(1.535,.158,.15,0),(1.585,.112,.12,0)],0,16,fold=.008)
  plate(cloth,[(-.13,1.54,.12),(.12,1.54,.12),(.06,1.36,.18),(-.035,1.31,.17)],.019)
 elif style=='mage':
  loft( trim,[(1.485,.142,.139,0),(1.556,.155,.145,0),(1.61,.113,.11,0)],0,16,fold=.005)
 elif style=='braid':
  sweep(trim,[(-.13,1.535,.075),(-.074,1.494,.147),(0,1.47,.172),(.08,1.494,.145),(.13,1.535,.075)],.025,.6)
  ball(gold,(0,1.455,.171),(.033,.035,.013),10,5)
 else:
  for s in [-1,1]:
   plate(linen,[(s*.105,1.54,.11),(s*.171,1.485,.137),(s*.075,1.384,.169),(s*.023,1.483,.17)],.014)
 part('Ceinture')
 w=waist*1.08; dd=dep*1.11
 loft(leather,[(.986,w,dd,0),(1.006,w+.01,dd+.01,0),(1.085,w,dd,0),(1.104,w-.012,dd-.009,0)],0,16)
 buckle(.018,1.049,dd+.013,.055,.039)
 if style in ('braid','wild'):
  box(leather,-w*.82,.921,dd*.82,.065,.073,.043,.015)
  box(trim,-w*.82,.959,dd*.98,.066,.030,.018,.006)
 if style=='sweep':
  for s in [-1,1]:sweep(leather,[(s*.148,1.482,.086),(s*.11,1.362,.151),(s*.065,1.207,.168),(s*.018,1.105,.167)],.018,.5)
 for s in [-1,1]:
  side='L' if s<0 else 'R'
  x=s*shoulder
  part('Manche'+side)
  def limb(c,rs,scale=k,fold=0.,hem=0.):
   loft(c,[(y,w*scale,dep*scale,z) for y,w,dep,z in rs],x,10,fold=fold,hem=hem)
  # Sleeves span the elbow for the exact existing two-bone weight gradient.
  limb(skin,[(1.057,.055,.057,0),(1.183,.067,.068,0),(1.311,.075,.077,0)])
  slim=.90 if style=='sweep' else (1.05 if style=='mage' else 1.0)
  limb(linen,[(1.23,.088,.092,0),(1.30,.096*slim,.10,0),(1.42,.101*slim,.1,0),(1.485,.107*slim,.104,0),(1.524,.090*slim,.09,0),(1.555,.06,.061,0),(1.57,.025,.026,0)],fold=.007,hem=.007)
  limb(trim,[(1.232,.091,.092,0),(1.248,.109,.112,0),(1.308,.106,.106,0),(1.326,.095,.096,0)],fold=.004,hem=.009)
  part('Poignet'+side)
  limb(skin,[(.897,.052,.059,.039),(1.023,.053,.057,.005),(1.13,.067,.068,0)])
  limb(leather,[(.943,.069,.073,.022),(1.037,.066,.071,0),(1.08,.082,.081,0)])
  for y in [.965,1.053]:limb(trim,[(y,.076,.079,.014),(y+.021,.079,.081,.013)])
  ball(skin,(x,.913,.055),(.064*k,.085*k,.075*k))
  for j in range(4):ball(skin,(x+(j-1.5)*.032*k,.887+.006*abs(j-1.5),.099*k),(.018*k,.041*k,.033*k),7,4)
  ball(skin,(x-s*.048*k,.95,.111*k),(.026*k,.047*k,.032*k),8,4)
  x=s*hip
  part('Jambe'+side)
  limb(pants,[(.401,.062,.07,0),(.511,.079,.081,0),(.591,.079,.09,0),(.781,.101,.114,0),(.91,.082,.090,0),(.966,.064,.073,0)],fold=.008)
  part('Botte'+side)
  limb(leather,[(.074,.095,.123,.02),(.185,.083,.101,0),(.247,.081,.084,0),(.36,.101,.107,0),(.406,.115,.114,0)])
  limb(trim,[(.32,.107,.116,0),(.406,.115,.121,0),(.423,.102,.11,0)])
  limb(sole,[(.001,.113,.182,.067),(.012,.124,.194,.067),(.058,.123,.19,.067)])
  limb(leather,[(.054,.116,.185,.065),(.119,.109,.177,.064),(.166,.098,.129,.034),(.193,.082,.099,.009)])
  limb(d['dark'],[(.184,.095,.127,.016),(.222,.098,.116,.009)])

def equipment(d):
 # The armour is a replacement garment, not just colour over the same mesh.
 # Copy the tunic for complete coverage and add the shaped vest over it.
 import copy
 parts['ArmureOption']=copy.deepcopy(parts['Pourpoint'])
 part('ArmureOption')
 t=d['torso']; dep=.147*d['limb']
 loft('777583',[(1.100,t*.79,dep*1.10,0),(1.18,t*.87,dep*1.16,0),(1.36,t*1.04,dep*1.26,.006),(1.48,t*1.01,dep*1.14,0),(1.53,.143,.126,0)],0,16,False)
 for sign in (-1,1):
  sweep(d['gold'],[(sign*.105,1.51,.115),(sign*t*.72,1.40,dep*1.16),(sign*t*.55,1.23,dep*1.22),(sign*.05,1.13,dep*1.18)],[.008,.013,.012,.008],.72,7)
  ball(d['gold'],(sign*t*.53,1.4,dep*1.16),(.019,.019,.011),8,4)
 # Discrete cap for a helmet: bangs and personal hairstyle still remain.
 part('CasqueOption')
 loft('A1A0AC',[(1.968,.280,.259,-.021),(2.020,.290,.274,-.018),(2.11,.250,.241,-.019),(2.175,.166,.167,-.019),(2.211,.065,.069,-.021)],0,20,False)
 loft('6E6372',[(1.965,.285,.264,-.018),(1.991,.292,.269,-.018)],0,20,False)
 for sign in (-1,1):
  ball(d['gold'],(sign*.25,1.988,.099),(.022,.023,.013),8,4)

for name,d in designs.items():
 parts={};head(d);outfit(d);equipment(d)
 bpy.ops.object.select_all(action='DESELECT')
 count=0
 for key,(vs,fs,cs,ss) in parts.items():
  if key.startswith(('Jambe','Botte')):
   vs=[(x+(1 if key.endswith('R') else -1)*max(0,.92-y)*.096,z,y) for x,z,y in vs]
  if key.startswith(('Manche','Poignet')):
   vs=[(x+(1 if key.endswith('R') else -1)*min(.06,max(0,1.48-y)*.105),z,y) for x,z,y in vs]
  if key in {'Visage','Chevelure','Meches','Regard','Queue','CasqueOption'}:
   vs=[(x*d['head'],z*.89,1.60+(y-1.60)*.93) for x,z,y in vs]
  m=bpy.data.meshes.new(key);m.from_pydata(vs,[],fs);m.update()
  attr=m.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
  for p,c,soft in zip(m.polygons,cs,ss):
   p.use_smooth=soft
   for j in p.loop_indices:attr.data[j].color=c
  bm=bmesh.new();bm.from_mesh(m);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(m);bm.free()
  m.materials.append(mat);o=bpy.data.objects.new(key,m);S.collection.objects.link(o);o.select_set(True)
  count+=sum(len(p.vertices)-2 for p in m.polygons)
 print(name,count)
 if blend_dir:
  for n in ('ArmureOption','CasqueOption'):bpy.data.objects[n].hide_set(True);bpy.data.objects[n].hide_render=True
  S.objects['Visage'].select_set(True)
  bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir/(name+'.blend')))
  for n in ('ArmureOption','CasqueOption'):bpy.data.objects[n].hide_set(False);bpy.data.objects[n].hide_render=False;bpy.data.objects[n].select_set(True)
 bpy.ops.export_scene.gltf(filepath=str(output/(name+'.glb')),export_format='GLB',use_selection=True,export_yup=True,export_vertex_color='ACTIVE',export_animations=False)
 for o in list(S.objects):bpy.data.objects.remove(o,do_unlink=True)
 for mesh in list(bpy.data.meshes):
  if mesh.users==0:bpy.data.meshes.remove(mesh)
