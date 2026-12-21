# Complete view sets for the retained B models.
# Usage: blender -b --python views.py -- <B_dir> <out_dir>
# Per class: one PNG with front / three-quarter / profile / back, one face close-up.
from pathlib import Path
import bpy,sys,math
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:]
src,out=(Path(p).resolve() for p in argv[:2]);out.mkdir(parents=True,exist_ok=True)
DRAFT='DRAFT' in os.environ if False else False
import os
CLASSES=['Tank','Chasseur','Assassin','Heal','Mage','Sylvain']
def point(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def studio():
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene
 s.render.engine='CYCLES';s.cycles.samples=14;s.cycles.use_denoising=False
 s.cycles.max_bounces=2;s.cycles.diffuse_bounces=1
 s.world=bpy.data.worlds.new("Studio World");s.world.color=(.59,.55,.56)
 s.view_settings.view_transform='Standard'
 bpy.ops.mesh.primitive_plane_add(size=300,location=(0,0,-.001))
 m=bpy.data.materials.new('Studio');m.diffuse_color=(.86,.80,.71,1);bpy.context.object.data.materials.append(m)
 m.use_nodes=True
 t=m.node_tree;n=t.nodes;link=t.links.new
 ao=n.new("ShaderNodeAmbientOcclusion");ao.inputs["Distance"].default_value=.32;ao.samples=8
 ao.inputs["Color"].default_value=(.82,.773,.729,1)
 em=n.new('ShaderNodeEmission');link(ao.outputs[0],em.inputs[0]);link(em.outputs[0],n.get("Material Output").inputs[0])
 for loc,power,size in [((-3,-4,6),390,4),((4,-1,3),170,4),((1,2,5),380,3)]:
  bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;point(l,(0,0,1.1))
 bpy.ops.object.camera_add(location=(0,-8,2.38));cam=bpy.context.object;point(cam,(0,0,1.25));cam.data.type='ORTHO';cam.data.ortho_scale=2.76;s.camera=cam
 return s
def pigment():
 m=bpy.data.materials.new('ink');m.use_nodes=True
 t=m.node_tree;n=t.nodes;link=t.links.new
 color=n.new('ShaderNodeVertexColor')
 geo=n.new('ShaderNodeNewGeometry')
 dot=n.new('ShaderNodeVectorMath');dot.operation='DOT_PRODUCT'
 link(geo.outputs['Normal'],dot.inputs[0]);dot.inputs[1].default_value=(-.45,-.62,.64)
 ramp=n.new('ShaderNodeValToRGB');cr=ramp.color_ramp
 cr.elements[0].position=.0;cr.elements[0].color=(.54,.41,.53,1)
 cr.elements[1].position=1;cr.elements[1].color=(1.19,1.12,.99,1)
 for p,c in [(.09,(.77,.67,.73,1)),(.40,(.83,.73,.77,1)),(.50,(1.025,.99,.94,1))]:
  cr.elements.new(p).color=c
 link(dot.outputs['Value'],ramp.inputs[0])
 mult=n.new('ShaderNodeMixRGB');mult.blend_type='MULTIPLY';mult.inputs[0].default_value=1
 link(color.outputs[0],mult.inputs[1]);link(ramp.outputs[0],mult.inputs[2])
 em=n.new('ShaderNodeEmission');link(mult.outputs[0],em.inputs[0])
 diff=n.new('ShaderNodeBsdfDiffuse');link(color.outputs[0],diff.inputs[0])
 blend=n.new('ShaderNodeMixShader');blend.inputs[0].default_value=.24
 link(em.outputs[0],blend.inputs[1]);link(diff.outputs[0],blend.inputs[2])
 link(blend.outputs[0],n.get('Material Output').inputs[0])
 return m
def group(d,n,x,yaw,mat,hide=()):
 bpy.ops.import_scene.gltf(filepath=str(d/(n+'.glb')))
 for o in list(bpy.context.selected_objects):
  if o.type!='MESH':continue
  if o.name.split('.')[0] in ('Marteau','Bouclier','Arc','Carquois','Corde'):o.hide_render=True
  if o.name.split('.')[0].rstrip('.0123456789') in hide:o.hide_render=True
  o.data.materials[0]=mat
  o.rotation_mode='XYZ';o.rotation_euler.z=math.radians(yaw)
  o.location.x=x
for n in CLASSES:
 s=studio();mat=pigment()
 for i,yaw in enumerate([0,43,90,157]):group(src,n,(i-1.5)*1.42,yaw,mat)
 s.render.resolution_x=2800;s.render.resolution_y=1100;s.render.resolution_percentage=100
 s.camera.data.ortho_scale=2.76*s.render.resolution_x/s.render.resolution_y
 s.render.filepath=str(out/(n+'.png'));bpy.ops.render.render(write_still=True)
 # Face close-up: tight orthographic crop on the head, front three-quarter.
 s=studio();mat=pigment()
 group(src,n,0,28,mat)
 cam=s.camera;cam.location=(0,-3,1.86);point(cam,(0,0,1.92));cam.data.ortho_scale=.72
 s.render.resolution_x=1100;s.render.resolution_y=900
 s.render.filepath=str(out/(n+'_visage.png'));bpy.ops.render.render(write_still=True)
