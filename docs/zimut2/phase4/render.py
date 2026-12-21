import bpy,sys,math
from mathutils import Vector
from pathlib import Path
src=Path(sys.argv[-2]).resolve();out=Path(sys.argv[-1]).resolve();out.mkdir(exist_ok=True)
def point(obj,target):obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
for name in ('Assassin','Heal','Mage','Sylvain'):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(src/(name+'.glb')))
 for ob in list(bpy.context.scene.objects):
  if ob.name.endswith('Option'):ob.hide_render=True
 s=bpy.context.scene
 s.render.engine='CYCLES';s.cycles.samples=24;s.cycles.use_denoising=False
 s.render.resolution_x=720;s.render.resolution_y=900;s.render.resolution_percentage=100
 s.world=bpy.data.worlds.new("Studio World");s.world.color=(.22,.22,.22)
 s.view_settings.view_transform='Standard'
 # Neutral blue-grey like the validated V3 previews.
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002))
 mat=bpy.data.materials.new('Studio');mat.diffuse_color=(.12,.18,.23,1);bpy.context.object.data.materials.append(mat)
 for loc,power,size in [((3,-4,6),520,4),((-4,-1,3),260,4),((1,3,5),550,3)]:
  bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;point(l,(0,0,1.1))
 bpy.ops.object.camera_add(location=(.85,-6,3.0));cam=bpy.context.object;point(cam,(0,0,1.09));cam.data.type='ORTHO';cam.data.ortho_scale=2.6;s.camera=cam
 s.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
