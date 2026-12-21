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
def face():
 global hair
 part('Visage')
 skin='F6C49D' if hunt else 'E4B38E';hair='C75A37' if hunt else 'E2DBD8';hi='F49A51' if hunt else 'FFF4DE';dark='A54932' if hunt else 'AEA3AA'
 rows=[(1.605,.04,.055,.139),(1.637,.119,.132,.086),(1.694,.19,.188,.055),(1.766,.245,.224,.022),(1.846,.263,.236,.006),(1.96,.269,.245,-.004),(2.067,.226,.211,-.014),(2.145,.122,.128,-.018),(2.165,.035,.04,-.015)]
 if not hunt:rows=[(y,w*1.1,d,z) for y,w,d,z in rows]
 rows=profile(rows,3)
 loft(skin,rows,0,36,False)
 def Z(x,y):
  for t,b in zip(rows,rows[1:]):
   if t[0]<=y<=b[0]:
    f=(y-t[0])/(b[0]-t[0]);w,d,z=[v+(u-v)*f for v,u in zip(t[1:],b[1:])];return z+d*sqrt(max(.01,1-(x/w)**2))
  return .21
 for s in [-1,1]:
  ball(skin,(s*(.249 if hunt else .279),1.79,-.014),(.065,.085,.051))
  ball('C7684C',(s*(.268 if hunt else .297),1.79,.019),(.035,.05,.024),8,4)
  if hunt:ball(gold,(s*.266,1.719,.023),(.014,.019,.013),8,4)
  def line(c,xy,r,l=.009):
   sweep(c,[(s*x,y,Z(x,y)+l) for x,y in xy],r,.58,6)
  part('Regard')
  top=[(.042,1.811),(.077,1.856),(.126,1.874),(.17,1.872),(.201,1.854)] if hunt else [(.045,1.82),(.082,1.836),(.128,1.85),(.173,1.856),(.201,1.851)]
  bot=[(.042,1.811),(.077,1.79),(.126,1.781),(.17,1.795),(.201,1.854)] if hunt else [(.045,1.82),(.082,1.799),(.128,1.79),(.173,1.798),(.201,1.851)]
  for i in range(4):plate('FFF2DF',[(s*x,y,Z(x,y)+.007) for x,y in [top[i],top[i+1],bot[i+1],bot[i]]],.005)
  for col,dx,dy,w,h,z in [('482029',0,0,.042,.044,.014),('E48213' if hunt else '3293D2',0,-.004,.036,.038,.019),('FFCB46' if hunt else '71DFFF',0,-.022,.028,.017,.024),('301923',0,.007,.022,.03,.028),('FFFAE5',-.012*s,.022,.011,.011,.036),('FFF0BB',.014*s,-.013,.005,.005,.036)]:
   cx=.121+dx;cy=(1.829 if hunt else 1.825)+dy
   if not hunt:h*=.78
   circle=[(cx+w*cos(k*pi/8),cy+h*sin(k*pi/8)) for k in range(16)]
   plate(col,[(s*x,y,Z(x,y)+z) for x,y in circle],.005)
  line('401820',top+[(.232,1.886 if hunt else 1.867)],[.002,.007,.012,.014,.013,.001],.034)
  line('81372B',bot,[.001,.002,.003,.004,.008],.013)
  if hunt:line('451920',[(.178,1.859),(.219,1.86),(.232,1.873)],[.009,.006,.001],.03)
  part('Visage')
  if hunt:
   line('80251B',[(.045,1.894),(.104,1.922),(.16,1.929),(.202,1.911)],[.009,.013,.009,.001],.015)
   for x,y in [(.09,1.755),(.135,1.746),(.165,1.763),(.186,1.748),(.118,1.767)]:ball('CB6743',(x*s,y,Z(x,y)+.004),(.004,.004,.004),6,3)
  else:
   line('F7E5D9',[(.023,1.854),(.067,1.866),(.138,1.906),(.192,1.921),(.246,1.894)],[.009,.03,.035,.027,.001],.041)
   if s<0:line('B85742',[(.187,1.784),(.162,1.758),(.161,1.704)],[.002,.007,.001])
  part('Visage')
 sweep('ED8B66' if hunt else 'D57C58',[(0,1.856,.226),(0,1.77,.25),(0,1.751,.264),(0,1.741,.249)],[.008,.022,.028,.012] if hunt else [.018,.038,.065,.042],1 if hunt else 1.1,7)
 line('8C332C',[(-.063,1.706),(-.025,1.695),(.012,1.692),(.05,1.701),(.078,1.718)] if hunt else [(-.1,1.68),(-.04,1.69),(0,1.69),(.06,1.69),(.099,1.68)],[.001,.005,.006,.004,.001],.01)
 part('Chevelure')
 loft(dark,[(1.756,.208,.136,-.137),(1.914,.286,.238,-.05),(2.018,.302,.277,-.021),(2.145,.236,.216,-.025),(2.213,.09,.113,-.035)],0,16)
 part('Meches')
 for s in [-1,1]:
  for j in range(3):
   a=-.06-j*.075
   sweep(hair if j!=1 else dark,[(s*.13,2.127,a),(s*.246,2.037-j*.045,a),(s*.299,1.921-j*.051,a+.01),(s*.354,1.884-j*.067,a+.014),(s*.399,1.916-j*.068,a+.018)],[.065,.093,.067,.028,.001],.9)
  if hunt:
   sweep(hair,[(s*.206,2.015,.113),(s*.243,1.908,.111),(s*.219,1.81,.116),(s*.24,1.722,.105),(s*.273,1.635,.121),(s*.247,1.572,.161)],[.045,.057,.032,.029,.019,.001],.78)
  else:
   part('Visage')
   sweep(hair,[(s*.255,1.885,.08),(s*.239,1.747,.106),(s*.249,1.63,.153),(s*.314,1.583,.188)],[.027,.058,.081,.002])
   for j in range(3):
    q=.06*j
    sweep([hi,hair,'E9DAD3'][j],[(s*(.028+q),1.657,.207-q*.3),(s*(.068+q),1.583,.242-q*.51),(s*(.087+q),1.496+j*.021,.226-q*.48),(s*(.045+q*1.85),1.395+j*.048,.214-q*.32)],[.042,.086,.061,.001],.86)
   sweep(hi,[(s*.002,1.724,.255),(s*.092,1.723,.245),(s*.172,1.687,.219),(s*.228,1.62,.218),(s*.268,1.602,.246)],[.013,.034,.033,.021,.001])
   part('Meches')
 if hunt:
  sweep(hair,[(-.07,2.122,.18),(.025,2.116,.239),(.074,2.04,.274),(.056,1.961,.286),(-.004,1.865,.286)],[.026,.082,.084,.051,.001],.68)
  sweep('D9694B',[(.015,2.136,.174),(.153,2.075,.206),(.213,1.982,.211),(.264,1.903,.198),(.343,1.86,.186),(.426,1.887,.16)],[.028,.086,.076,.056,.031,.001],.72)
  sweep(hair,[(-.006,2.127,.18),(-.115,2.079,.229),(-.191,1.982,.211),(-.29,1.927,.157),(-.378,1.946,.102)],[.023,.074,.054,.03,.001])
  sweep(hi,[(-.026,2.108,.239),(-.118,2.064,.285),(-.212,1.967,.254),(-.302,1.941,.191)],[.002,.016,.009,.001])
  sweep('DD7655',[(.106,2.105,.102),(.29,2.06,.105),(.362,2.016,.082),(.413,1.943,.071)],[.046,.058,.032,.001])
  sweep('D86946',[(.048,2.126,-.035),(.179,2.227,.038),(.25,2.201,.055),(.294,2.148,.09)],[.043,.034,.021,.001])
  part('Queue')
  for j in range(4):
   z=-.21+j*.078
   sweep(['9D432E','B95239','D56A4A','AE4935'][j],[(-.123,2.113,z),(-.222,2.237,z),(-.338,2.285-j*.021,z),(-.479,2.218-j*.035,z),(-.544+j*.026,2.062-j*.026,z),(-.599+j*.048,1.905-j*.086,z),(-.699+j*.077,1.89-j*.104,z),(-.763+j*.129,1.988-j*.157,z)],[.041,.103,.119,.137,.099,.063,.029,.001],.73,8)
  sweep(hi,[(-.174,2.234,.034),(-.312,2.297,.043),(-.434,2.232,.057),(-.532,2.093,.052)],[.003,.024,.021,.001])
  sweep('754134',[(-.134,2.105,-.095),(-.197,2.181,-.096)],.127,1,12)
  sweep(gold,[(-.157,2.134,-.096),(-.168,2.148,-.096)],.131,1,12)
 else:
  for j in range(3):
   z=.213-.111*j
   sweep([hi,'EEDDD9',hair][j],[(.028+j*.035,1.973+j*.046,z),(.124,2.097+j*.029,z),(.058,2.196+j*.018,z),(-.063,2.215-j*.029,z),(-.184,2.133-j*.047,z),(-.31,2.067-j*.056,z),(-.394,2.126-j*.076,z)],[.001,.076,.069,.061,.052,.025,.001],.98)
  part('Visage')
  sweep('F5E5D9',[(0,1.654,.221),(.001,1.587,.266),(.019,1.46,.262),(-.012,1.35,.233)],[.044,.086,.07,.001],.79)
  part('Meches')
  sweep(hair,[(.093,2.13,.14),(.237,2.042,.163),(.302,1.987,.105),(.37,2.025,.07)],[.042,.073,.04,.001])
 for j in range(-3,4):
  a=j*.058
  sweep(hair if j%2 else ('A84735' if hunt else 'B6A7AE'),[(a*.64,2.139,-.159),(a,2.004,-.258+.063*abs(j)/3),(a*1.14,1.871,-.273+.052*abs(j)/3),(a*1.28,1.754,-.224),(a*1.49,1.679+.025*abs(j),-.214)],[.046,.078,.073,.043,.001],.64)
 if hunt:
  sweep('CD6144',[(-.201,2.212,.01),(-.318,2.228,.071),(-.455,2.151,.083),(-.492,2.024,.091),(-.569,1.919,.089),(-.682,1.947,.087)],[.039,.078,.069,.055,.033,.001],.68)
  sweep('E47853',[(-.492,2.091,.066),(-.534,1.934,.083),(-.549,1.771,.074),(-.499,1.698,.055),(-.459,1.728,.046)],[.022,.052,.045,.02,.001],.69)
 else:
  sweep('F0E7DF',[(.111,2.126,.14),(.023,2.111,.234),(-.082,2.066,.238),(-.202,2.032,.18),(-.295,1.975,.156)],[.037,.053,.056,.033,.001])
  for s in [-1,1]:
   sweep('EFE2D8',[(s*.185,2.094,.126),(s*.261,2.029,.11),(s*.307,1.945,.08),(s*.401,1.94,.04)],[.042,.064,.046,.001])
   part('Visage')
   sweep('E0CDCA',[(s*.207,1.695,.185),(s*.208,1.602,.191),(s*.198,1.529,.219),(s*.237,1.461,.231)],[.043,.061,.049,.001])
   part('Meches')
gold='E7AB62';leather='673828';sole='351F25';strap='914B2C'
def body():
 skin='F6C49D' if hunt else 'E4B38E';cloth='618A4B' if hunt else '4A78AD';linen='E4BE81' if hunt else 'E1D2B9';pants='3C6C60' if hunt else '3F5773'
 part('Bassin')
 loft(pants,[(.817,.164,.119,0),(.901,.219,.154,0),(1.02,.185,.126,0)])
 part('Pourpoint')
 loft(cloth,[(.885,.24,.174,0),(.935,.217,.165,0),(1.095,.157,.132,0),(1.205,.167,.129,0),(1.37,.217,.162,.006),(1.47,.224,.141,0),(1.535,.148,.11,0)] if hunt else [(.855,.347,.234,0),(.945,.332,.234,0),(1.06,.283,.205,0),(1.206,.284,.215,0),(1.414,.383,.253,0),(1.552,.372,.197,0),(1.606,.167,.16,0)],0,16,fold=.011 if hunt else .016,hem=.027 if hunt else .039)
 part('Col')
 loft(skin,[(1.46,.105,.1,0),(1.57,.087,.086,0),(1.714,.098,.103,.015)])
 if hunt:
  loft('BD4335',[(1.46,.151,.14,0),(1.524,.182,.176,0),(1.575,.15,.142,0),(1.59,.102,.107,0)],fold=.008,hem=.016)
  # Folded scarf, tucked diagonally under the shoulder strap.
  plate('DA5B43',[(-.156,1.536,.113),(-.035,1.46,.195),(.085,1.424,.181),(.044,1.306,.189)],.023)
  plate('BA4236',[(-.035,1.46,.195),(.173,1.515,.113),(.12,1.418,.179),(.044,1.306,.2),(.085,1.424,.19)],.018)
  sweep('933B36',[(-.146,1.558,.103),(-.057,1.522,.17),(.081,1.491,.187),(.172,1.53,.1)],[.016,.031,.029,.009])
  sweep(leather,[(-.207,1.486,.074),(-.142,1.386,.153),(-.015,1.259,.16),(.148,1.103,.09)],.033,.38)
  for y in [1.145,1.209,1.269]:ball(gold,(.048,y,.145),(.01,.012,.01),7,4)
  part('Carquois')
  sweep('5E3026',[(-.052,1.008,-.199),(.295,1.568,-.249)],[.076,.103],1,10)
  sweep(strap,[(.268,1.527,-.245),(.296,1.571,-.25)],.112,1,10)
  for j in range(3):
   a=.237+.061*j;b=1.745+.042*(j%2)
   sweep('B27B46',[(a,1.538,-.248),(a+.125,b,-.244)],.009,1,6)
   plate('E5BF89',[(a+.045,b-.058,-.242),(a+.066,b+.014,-.242),(a+.127,b+.04,-.242),(a+.142,b-.022,-.242),(a+.1,b-.062,-.242)])
 else:
  for s in [-1,1]:
   plate('516CAB',[(s*.118,1.585,.139),(s*.302,1.532,.184),(s*.186,1.456,.246),(s*.044,1.298,.251)],.038)
   plate('425D9B',[(s*.008,1.063,.231),(s*.193,1.04,.186),(s*.269,.824,.154),(s*.103,.765,.236)],.055)
   sweep(gold,[(s*.073,1.35,.265),(-s*.073,1.247,.247)],.012)
 part('Ceinture')
 w=.205 if hunt else .302;d=.164 if hunt else .234
 loft(leather,[(.988,w,d,0),(1.007,w+.01,d+.01,0),(1.1,w-.009,d,0),(1.11,w-.022,d-.011,0)],0,16)
 buckle(.018,1.052,d+.013,.067,.05)
 if hunt:
  box(leather,-.159,.925,.16,.082,.101,.054,.021);box(strap,-.159,.978,.21,.084,.047,.015);box(gold,-.159,.94,.235,.014,.026,.008)
 for s in [-1,1]:
  side='L' if s<0 else 'R';x=s*(.247 if hunt else .419);k=1 if hunt else 1.47
  part('Manche'+side)
  def limb(c,rs,k=k,fold=0.0,hem=0.0):loft(c,[(y,w*k,d*k,z) for y,w,d,z in rs],x,10,fold=fold,hem=hem)
  limb(skin,[(1.067,.057,.058,0),(1.183,.071,.071,0),(1.311,.079,.081,0)])
  limb(linen,[(1.237,.089,.092,0),(1.3,.103,.102,0),(1.42,.101,.1,0),(1.485,.109,.106,0),(1.524,.096,.095,0),(1.555,.063,.065,0),(1.57,.026,.028,0)],fold=.006 if hunt else .009,hem=.006)
  limb('E7C993' if hunt else 'E2D4BF',[(1.232,.091,.092,0),(1.248,.118,.116,0),(1.308,.115,.111,0),(1.326,.098,.097,0)],fold=.004,hem=.009)
  part('Poignet'+side)
  limb(skin,[(.897,.052,.059,.039),(1.023,.053,.057,.005),(1.13,.067,.068,0)])
  limb(leather,[(.943,.069,.073,.022),(1.037,.066,.071,0),(1.08,.082,.081,0)])
  for y in [.965,1.053]:limb(strap,[(y,.076,.079,.014),(y+.021,.079,.081,.013)])
  ball(leather if hunt else skin,(x,.913,.055),(.069*k,.085*k,.082*k))
  for j in range(4):ball(skin,(x+(j-1.5)*.032*k,.887+.006*abs(j-1.5),.099*k),(.019*k,.043*k,.034*k),7,4)
  ball(skin,(x-s*.048*k,.95,.111*k),(.029*k,.05*k,.034*k),8,4)
  x=s*(.113 if hunt else .166);k=1 if hunt else 1.37
  part('Jambe'+side)
  limb(pants,[(.401,.062,.071,0),(.511,.079,.081,0),(.591,.079,.09,0),(.781,.106,.114,0),(.91,.101,.108,0),(.966,.074,.082,0)],k,fold=.009 if hunt else .012)
  if hunt and s<0:
   box('86604D',x,.608,.086,.046,.057,.009,.006)
   for a in [-1,1]:box('E5B781',x+.043*a,.608,.098,.016,.004,.004,.002)
  part('Botte'+side)
  limb('643226',[(.074,.095,.123,.02),(.185,.083,.101,0),(.247,.081,.084,0),(.36,.101,.107,0),(.406,.115,.114,0)],k)
  limb('98512F',[(.32,.107,.116,0),(.406,.115,.121,0),(.423,.102,.11,0)],k)
  plate('AC5D34',[(x-.096*k,.39,.081*k),(x+.074*k,.41,.109*k),(x+.026*k,.265,.14*k)],.035)
  limb(sole,[(.001,.113,.182,.067),(.012,.124,.194,.067),(.058,.123,.19,.067)],k)
  limb('78402A',[(.054,.116,.185,.065),(.119,.109,.177,.064),(.166,.098,.129,.034),(.193,.082,.099,.009)],k)
  limb('4E2921',[(.184,.095,.127,.016),(.222,.098,.116,.009)],k)
 if hunt:
  part('Arc')
  x=-.247
  sweep('844224',[(x-.24,.318,.074),(x-.179,.388,.074),(x-.16,.55,.074),(x-.118,.682,.074),(x,.861,.074),(x,.994,.074),(x-.111,1.15,.074),(x-.163,1.32,.074),(x-.179,1.478,.074),(x-.24,1.527,.074)],[.008,.019,.027,.028,.024,.027,.029,.029,.017,.007])
  part('Corde')
  sweep('E0BE80',[(x-.24,.318,.074),(x-.24,1.527,.074)],.003)
  part('Arc')
  for y in [.4,1.43]:sweep(gold,[(x-.18,y,.074),(x-.17,y+.04,.074)],.025)
 else:
  part('Marteau')
  sweep('7B4025',[(.419,1.1,.1),(.419,.464,.1)],.038)
  box('625566',.419,.511,.096,.199,.092,.093,.025)
  for s in [-1,1]:box('A99792',.419+.185*s,.511,.096,.04,.113,.114,.019)
  box(gold,.419,.51,.192,.041,.041,.012)
  part('Bouclier')
  x=-.42
  for c,z,r in [('49373A',.186,.394),('A18B82',.244,.393),('50302A',.266,.343),('935032',.277,.331)]:
   sweep(c,[(x,.935,z-.062),(x,.935,z)],r,1,24,(0,1,0))
  for i in range(-2,3):
   u=i*.122;h=sqrt(.33**2-u*u)
   sweep('5F3428',[(x+u,.935-h,.278),(x+u,.935+h,.278)],.006)
  for j in range(12):
   t=j*pi/6;ball('D9B48C',(x+.366*cos(t),.935+.366*sin(t),.25),(.018,.018,.015),7,4)
for hunt in [True,False]:
 parts={};name='Chasseur' if hunt else 'Tank'
 face();body()
 bpy.ops.object.select_all(action='DESELECT')
 count=0
 for key,(vs,fs,cs,ss) in parts.items():
  if key.startswith(("Jambe","Botte")):vs=[(x+(1 if key.endswith("R") else -1)*max(0,.92-y)*(.096 if hunt else .104),z,y) for x,z,y in vs]
  if key in ["MancheL","MancheR","PoignetL","PoignetR","Arc","Corde","Marteau","Bouclier"]:vs=[(x+(1 if key.endswith("R") or key=="Marteau" else -1)*min(.06,max(0,1.48-y)*.105),z,y) for x,z,y in vs]
  # Whole-mesh coordinated proportions. Joint heights stay unchanged so that
  # all equipment and existing procedural animation remain compatible.
  head_parts={'Visage','Chevelure','Meches','Regard','Queue'}
  arm_parts={'MancheL','MancheR','PoignetL','PoignetR','Arc','Corde','Marteau','Bouclier'}
  if key in head_parts:
   sx=.89 if hunt else .86;sy=.94 if hunt else .93;sz=.90 if hunt else .89
   vs=[(x*sx,z*sz,1.60+(y-1.60)*sy) for x,z,y in vs]
  elif key in ('Pourpoint','Col','Ceinture','Bassin','Carquois'):
   sx=.96 if hunt else .90;sz=.96 if hunt else .93
   vs=[(x*sx,z*sz,y) for x,z,y in vs]
  elif key in arm_parts:
   side=1 if key.endswith('R') or key=='Marteau' else -1
   old=side*(.247 if hunt else .419)
   new=side*(.237 if hunt else .377)
   scale=(.92 if hunt else .88) if key.startswith(('Manche','Poignet')) else 1.0
   depth=scale
   vs=[(new+(x-old)*scale,z*depth,y) for x,z,y in vs]
  elif key.startswith(('Jambe','Botte')):
   side=1 if key.endswith('R') else -1
   center=side*(.113 if hunt else .166)
   sx=.91 if hunt else .89
   sz=.94 if hunt else .93
   vs=[(center+(x-center)*sx,z*sz,y) for x,z,y in vs]
  m=bpy.data.meshes.new(key);m.from_pydata(vs,[],fs);m.update()
  attr=m.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
  for p,c,soft in zip(m.polygons,cs,ss):
   p.use_smooth=soft
   for j in p.loop_indices:attr.data[j].color=c
  bm=bmesh.new();bm.from_mesh(m);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(m);bm.free()
  m.materials.append(mat);o=bpy.data.objects.new(key,m);S.collection.objects.link(o);o.select_set(True)
  count+=sum(len(p.vertices)-2 for p in m.polygons)
 print(name,count)
 if blend_dir:bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir/(name+'.blend')))
 bpy.ops.export_scene.gltf(filepath=str(output/(name+'.glb')),export_format='GLB',use_selection=True,export_yup=True,export_vertex_color='ACTIVE',export_animations=False)
 for o in list(S.objects):bpy.data.objects.remove(o,do_unlink=True)
