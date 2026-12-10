"""Convert a Meshy FBX export into a game-ready GLB for Godot.

Decimates to a triangle budget, centres the mesh, scales its largest
dimension to 1.0 (so it matches the game's size-1 collision sphere),
rebuilds the material with 1024px base colour + normal maps packed in,
renders 4 preview PNGs, and exports a GLB.

Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background \
    --python tools/meshy_to_glb.py -- <export.fbx> <texture_dir> <out.glb> <preview_dir> [target_tris] [rotate_z_deg]

The game treats Godot's -Z as "forward", which is Blender's +Y. Check the
previews: if the creature's face shows in front_negY.png, pass rotate_z_deg=180
so it faces forward in game.

Example:
  .../Blender --background --python tools/meshy_to_glb.py -- \
    meshes/Meshy_..._fbx/Meshy_....fbx meshes/Meshy_..._fbx models/player/urchin.glb /tmp/previews 40000
"""
import bpy, sys, os, math, tempfile
from mathutils import Vector
args = sys.argv[sys.argv.index("--")+1:]
fbx, tex_dir, out_glb, render_dir = args[0], args[1], args[2], args[3]
target_tris = int(args[4]) if len(args) > 4 else 40000
rotate_z_deg = float(args[5]) if len(args) > 5 else 0.0
base = os.path.splitext(os.path.basename(fbx))[0]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=fbx)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
tris = sum(len(p.vertices)-2 for p in obj.data.polygons)

# Decimate
mod = obj.modifiers.new("Decimate", 'DECIMATE')
mod.decimate_type = 'COLLAPSE'
mod.ratio = min(1.0, target_tris / tris)
bpy.ops.object.modifier_apply(modifier=mod.name)
new_tris = sum(len(p.vertices)-2 for p in obj.data.polygons)
print(f"DECIMATE {tris} -> {new_tris}")

# Face the game's forward axis, then centre on bounds and normalise largest dimension to 1.0
obj.rotation_euler.z += math.radians(rotate_z_deg)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = [v.co for v in obj.data.vertices]
mn = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
mx = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
centre, dim = (mn+mx)/2, max(mx-mn)
for v in obj.data.vertices:
    v.co = (v.co - centre) / dim
print("DIM after", tuple(round(x,3) for x in (mx-mn)/dim))
bpy.ops.object.shade_smooth()

# Rebuild material: base colour + normal map at 1024px, packed into the GLB
def load(suffix, colorspace):
    img = bpy.data.images.load(os.path.join(tex_dir, base + suffix + ".png"))
    img.scale(1024, 1024)
    # Save the resized pixels first; pack() alone would embed the original file.
    img.filepath_raw = os.path.join(tempfile.mkdtemp(), base + suffix + ".png")
    img.file_format = 'PNG'
    img.save()
    img.colorspace_settings.name = colorspace
    img.pack()
    return img
mat = bpy.data.materials.new(os.path.splitext(os.path.basename(out_glb))[0].title())
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
col = nt.nodes.new("ShaderNodeTexImage"); col.image = load("", "sRGB")
nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
nrm_tex = nt.nodes.new("ShaderNodeTexImage"); nrm_tex.image = load("_normal", "Non-Color")
nrm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(nrm_tex.outputs["Color"], nrm.inputs["Color"])
nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
bsdf.inputs["Metallic"].default_value = 0.0
bsdf.inputs["Roughness"].default_value = 0.55
obj.data.materials.clear()
obj.data.materials.append(mat)

# Preview renders from 4 sides (Blender axes: -Y is "front")
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.color_type = 'TEXTURE'
scene.display.shading.light = 'STUDIO'
scene.render.resolution_x = scene.render.resolution_y = 400
world = bpy.data.worlds.new("W"); scene.world = world
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
for name, pos in {"front_negY": (0,-2.5,0), "back_posY": (0,2.5,0), "right_posX": (2.5,0,0), "left_negX": (-2.5,0,0)}.items():
    cam.location = pos
    d = Vector((0,0,0)) - Vector(pos)
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(render_dir, name + ".png")
    bpy.ops.render.render(write_still=True)

# Export GLB (+Y up; Blender -Y front becomes glTF +Z)
bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', use_selection=False,
                          export_image_format='AUTO', export_apply=True)
print("EXPORTED", out_glb, os.path.getsize(out_glb))
