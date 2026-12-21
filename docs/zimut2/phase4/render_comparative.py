# Renders prototype comparatives from the generated GLBs.
# Usage: blender -b --python render_v4.py -- <base_dir> <A_dir> <B_dir> <out_dir>
# Same studio (camera, lights, pigment shader) as docs/zimut2/phase4/render.py.
from pathlib import Path
import bpy,sys,math,os
from mathutils import Vector

argv=sys.argv[sys.argv.index('--')+1:]
base_dir,dirA,dirB,out_dir=(Path(p).resolve() for p in argv[:4])
out_dir.mkdir(parents=True,exist_ok=True)
DRAFT='DRAFT' in os.environ
CLASSES=['Tank','Chasseur','Assassin','Heal','Mage','Sylvain']
DIRS={'base':base_dir,'A':dirA,'B':dirB}

def point(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def studio(w,h):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene
 s.render.engine='CYCLES';s.cycles.samples=5 if DRAFT else 14;s.cycles.use_denoising=False
 s.cycles.max_bounces=2;s.cycles.diffuse_bounces=1
 s.world=bpy.data.worlds.new("Studio World");s.world.color=(.59,.55,.56)
 s.view_settings.view_transform='Standard'
 bpy.ops.mesh.primitive_plane_add(size=300,location=(0,0,-.001))
 mat=bpy.data.materials.new('Studio');mat.diffuse_color=(.86,.80,.71,1);bpy.context.object.data.materials.append(mat)
 mat.use_nodes=True
 tree=mat.node_tree; nodes=tree.nodes; link=tree.links.new
 ao=nodes.new("ShaderNodeAmbientOcclusion");ao.inputs["Distance"].default_value=.32;ao.samples=8
 ao.inputs["Color"].default_value=(.82,.773,.729,1)
 emit=nodes.new('ShaderNodeEmission');link(ao.outputs[0],emit.inputs[0]);link(emit.outputs[0],nodes.get("Material Output").inputs[0])
 for loc,power,size in [((-3,-4,6),390,4),((4,-1,3),170,4),((1,2,5),380,3)]:
  bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;point(l,(0,0,1.1))
 bpy.ops.object.camera_add(location=(0,-8,2.38));cam=bpy.context.object;point(cam,(0,0,1.25));cam.data.type='ORTHO';cam.data.ortho_scale=2.76;s.camera=cam
 return s

def pigment():
 m=bpy.data.materials.new('V3 ink preview');m.use_nodes=True
 tree=m.node_tree;nodes=tree.nodes;link=tree.links.new
 color=nodes.new('ShaderNodeVertexColor')
 geo=nodes.new('ShaderNodeNewGeometry')
 dot=nodes.new('ShaderNodeVectorMath');dot.operation='DOT_PRODUCT'
 link(geo.outputs['Normal'],dot.inputs[0]);dot.inputs[1].default_value=(-.45,-.62,.64)
 ramp=nodes.new('ShaderNodeValToRGB');cr=ramp.color_ramp
 cr.elements[0].position=.0;cr.elements[0].color=(.54,.41,.53,1)
 cr.elements[1].position=1;cr.elements[1].color=(1.19,1.12,.99,1)
 for t,c in [(.09,(.77,.67,.73,1)),(.40,(.83,.73,.77,1)),(.50,(1.025,.99,.94,1))]:
  cr.elements.new(t).color=c
 link(dot.outputs['Value'],ramp.inputs[0])
 mult=nodes.new('ShaderNodeMixRGB');mult.blend_type='MULTIPLY';mult.inputs[0].default_value=1
 link(color.outputs[0],mult.inputs[1]);link(ramp.outputs[0],mult.inputs[2])
 emit=nodes.new('ShaderNodeEmission');link(mult.outputs[0],emit.inputs[0])
 diff=nodes.new('ShaderNodeBsdfDiffuse');link(color.outputs[0],diff.inputs[0])
 blend=nodes.new('ShaderNodeMixShader');blend.inputs[0].default_value=.24
 link(emit.outputs[0],blend.inputs[1]);link(diff.outputs[0],blend.inputs[2])
 link(blend.outputs[0],nodes.get('Material Output').inputs[0])
 return m

def group(src,n,x,yaw,mat):
 bpy.ops.import_scene.gltf(filepath=str(src/(n+'.glb')))
 for o in list(bpy.context.selected_objects):
  if o.type!='MESH':continue
  if o.name.split('.')[0] in ('Marteau','Bouclier','Arc','Carquois','Corde'):
   o.hide_render=True
  o.data.materials[0]=mat
  o.rotation_mode='XYZ';o.rotation_euler.z=math.radians(yaw)
  o.location.x=x

def render(label,entries,w,h,ortho=2.76):
 s=studio(w,h);s.camera.data.ortho_scale=ortho*w/h;mat=pigment()
 for src,n,x,yaw in entries:group(src,n,x,yaw,mat)
 s.render.resolution_x=w;s.render.resolution_y=h;s.render.resolution_percentage=55 if DRAFT else 100
 s.render.filepath=str(out_dir/(label+'.png'));bpy.ops.render.render(write_still=True)

# One comparative row per class: base | B (retained), three-quarter view.
for n in CLASSES:
 entries=[(base_dir,n,-.75,35),(dirB,n,.75,35)]
 render('compare_'+n,entries,1600,1000)
# Full six-hero line-up for the retained variant.
render('equipe_base',[(base_dir,n,(i-2.5)*1.46,8 if i<3 else -8) for i,n in enumerate(CLASSES)],3440,1060)
render('equipe_B',[(dirB,n,(i-2.5)*1.46,8 if i<3 else -8) for i,n in enumerate(CLASSES)],3440,1060)
