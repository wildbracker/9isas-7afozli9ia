"""Blender 5.1: blender -b --factory-startup --python-exit-code 1 -P art/cast/build.py
Append -- --preview to also render the cast into a temporary directory.
Append -- --zarzour-only to rebuild only the human portrait. The remaining cast
comes from the existing textured 7afozli9 scan in assets/.
"""
from math import cos, pi, sin
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'cast'
CTX = bpy.context
OPS = bpy.ops


def prepare(base):
    """Collapse the source's ~2 million triangles to ~32k, retaining its UVs."""
    OPS.wm.read_factory_settings(use_empty=True)
    source = base.parent / '7afozli9.glb'
    with ZipFile(ROOT / 'assets' / '7afozli9.zip') as archive:
        source.write_bytes(archive.read(source.name))
    OPS.import_scene.gltf(filepath=str(source))
    scan = bpy.data.objects['Mesh_0']
    mesh = scan.data.copy()
    # Bake source bind transform. Blender -Y maps to glTF +Z.
    mesh.transform(Matrix.Scale(1.85 / scan.dimensions.z, 4) @
                   Matrix.Rotation(-pi / 2, 4, 'Z') @ scan.matrix_world)
    OPS.object.select_all(action='SELECT')
    OPS.object.delete()
    body = bpy.data.objects.new('body', mesh)
    CTX.collection.objects.link(body)
    CTX.view_layer.objects.active = body
    body.select_set(True)
    body.vertex_groups.clear()
    OPS.object.mode_set(mode='EDIT')
    OPS.mesh.select_all(action='SELECT')
    OPS.mesh.remove_doubles(threshold=0.00001)
    OPS.object.mode_set(mode='OBJECT')
    mod = body.modifiers.new('Reduce', 'DECIMATE')
    mod.ratio = 0.016
    OPS.object.modifier_apply(modifier=mod.name)
    OPS.wm.save_as_mainfile(filepath=str(base))


def mat(name, rgb, metal=0, glow=0):
    m = bpy.data.materials.new(name)
    m.use_backface_culling = True
    shader = m.node_tree.nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value = (*rgb, 1)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = .32 if metal else .61
    if glow:
        shader.inputs['Emission Color'].default_value = (*rgb, 1)
        shader.inputs['Emission Strength'].default_value = glow
    return m


def palette():
    global gold, dark, ivory, red, teal, straw, skin
    gold = mat('Brass', (.85, .44, .07), .73)
    dark = mat('Tar', (.015, .011, .018))
    ivory = mat('Ivory', (.86, .73, .54))
    red = mat('Carmine', (.47, .012, .027))
    teal = mat('Petrol', (.012, .086, .102))
    straw = mat('Reed', (.62, .355, .096))
    skin = mat('Hand', (.21, .15, .053))


def finish(m, smooth=True):
    obj = CTX.object
    obj.data.materials.append(m)
    if smooth:
        for face in obj.data.polygons:
            face.use_smooth = len(face.vertices) <= 4
    return obj


def oval(m, center, scale, rotation=(0, 0, 0)):
    OPS.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=center,
                                    rotation=rotation)
    obj = finish(m)
    obj.scale = scale
    return obj


def frustum(m, center, r1, r2, depth):
    OPS.mesh.primitive_cone_add(vertices=36, radius1=r1, radius2=r2, depth=depth,
                               location=center)
    return finish(m)


def ring(m, center, radius, thickness, rotation=(0, 0, 0)):
    OPS.mesh.primitive_torus_add(major_radius=radius, minor_radius=thickness,
                                major_segments=36, minor_segments=8,
                                location=center, rotation=rotation)
    return finish(m)


def tube(m, *path, n=10, smooth=True):
    """Variable-width bent tubes. Transport the radial axis around each curve."""
    points = [Vector(row[:3]) for row in path]
    verts = []
    faces = []
    axis = (points[1] - points[0]).orthogonal()
    for i, p in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        v = tangent.cross(axis).normalized()
        axis = v.cross(tangent)
        for j in range(n):
            a = 2 * pi * j / n
            verts.append(p + path[i][3] * (cos(a) * axis + sin(a) * v))
            if i:
                a, b = i * n + j, i * n + (j + 1) % n
                faces.append((a - n, b - n, b, a))
    faces.extend([tuple(reversed(range(n))), tuple(range(len(verts)-n, len(verts)))])
    mesh = bpy.data.meshes.new(m.name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(m.name, mesh)
    CTX.collection.objects.link(obj)
    CTX.view_layer.objects.active = obj
    return finish(m, smooth)


def fisherman():
    # Reed hat with a woven edge, silk band and red float.
    frustum(straw, (0, -.04, 1.82), .634, .304, .106)
    frustum(straw, (0, -.04, 1.941), .312, .224, .203)
    frustum(teal, (0, -.04, 1.906), .31, .28, .073)
    for i in range(7):
        ring(straw if i else teal, (0, -.04, 1.77+i*.014), .63-i*.044, .009)
    for s in [-1, 1]:
        tube(ivory, (0, -.565, 1.488, .037), (s*.105, -.557, 1.491, .052),
             (s*.207, -.475, 1.47, .042), (s*.296, -.394, 1.477, .026),
             (s*.315, -.35, 1.535, .005))
        before = set(CTX.scene.objects)
        # Rolled oilskin sleeves and three-fingered hands.
        tube(teal, (s*.21, .01, 1.158, .108), (s*.333, -.017, 1.103, .104),
             (s*.47, -.11, .87, .074))
        tube(straw, (s*.43, -.082, .94, .09), (s*.47, -.11, .87, .083))
        if s > 0:
            tube(skin, (.46, -.106, .88, .071), (.52, -.167, .842, .067),
                 (.589, -.378, 1.041, .055))
            oval(skin, (.59, -.43, 1.067), (.086, .084, .097))
            for i in range(3):
                oval(skin, (.57+i*.012, -.488, 1.014+i*.055), (.087, .041, .032))
            oval(skin, (.532, -.462, 1.11), (.032, .06, .05))
        else:
            tube(skin, (-.46, -.106, .88, .071), (-.46, -.16, .78, .06),
                 (-.377, -.216, .619, .046))
            oval(skin, (-.373, -.217, .6), (.071, .068, .085))
            for i in range(3):
                oval(skin, (-.416+i*.047, -.241, .548), (.026, .029, .066))
        for obj in set(CTX.scene.objects) - before:
            obj["joint"] = "ArmL" if s > 0 else "ArmR"
    before = set(CTX.scene.objects)
    # Split bamboo rod, whipping, reel and line down to a striped float.
    tube(dark, (.455, -.42, .687, .038), (.68, -.47, 1.315, .029))
    tube(straw, (.67, -.467, 1.29, .027), (.85, -.5, 1.805, .019),
         (1.032, -.503, 2.152, .012), (1.262, -.51, 2.382, .006))
    for p, q in [((.672, -.465, 1.29, .033), (.685, -.47, 1.328, .033)),
                 ((.845, -.5, 1.791, .022), (.858, -.5, 1.824, .022)),
                 ((1.021, -.503, 2.129, .016), (1.04, -.503, 2.16, .016))]:
        tube(red, p, q)
    ring(gold, (.717, -.454, 1.186), .081, .018, (pi/2, 0, 0))
    oval(teal, (.717, -.454, 1.186), (.067, .05, .067))
    tube(ivory, (.73, -.46, 1.19, .004), (1.262, -.51, 2.382, .004),
         (1.262, -.51, 1.212, .004), n=5)
    oval(red, (1.262, -.51, 1.224), (.053, .053, .091))
    frustum(ivory, (1.262, -.51, 1.224), .055, .055, .04)
    tube(dark, (1.262, -.51, 1.17, .007), (1.262, -.51, 1.04, .007),
         (1.231, -.51, 1.023, .007), (1.207, -.51, 1.067, .001))
    for obj in set(CTX.scene.objects) - before:
        obj["joint"] = "ArmL"


def revenant():
    fire = mat('Kiln', (1, .037, .008), glow=4)
    light = mat('White hot', (1, .61, .24), glow=5)
    shell = mat('Obsidian', (.04, .02, .034), .46)
    # Shattered wedding halo hung behind the head.
    ring(fire, (0, .38, 1.53), .695, .011, (pi/2, 0, 0))
    ring(gold, (0, .39, 1.53), .724, .019, (pi/2, 0, 0))
    for i in range(18):
        a = i*pi/9
        x, z = cos(a), sin(a)
        tube(shell, (.68*x, .38, 1.53+.68*z, .022), (.757*x, .38, 1.53+.757*z, .045),
             (.85*x, .38, 1.53+.85*z, .002), n=4, smooth=False)
    for s in [-1, 1]:
        # Curved split horns.
        tube(shell, (s*.2, -.025, 1.68, .147), (s*.35, -.025, 1.838, .118),
             (s*.442, -.07, 2.033, .076), (s*.427, -.116, 2.27, .045),
             (s*.34, -.196, 2.523, .001), smooth=False)
        tube(shell, (s*.405, -.072, 1.98, .081), (s*.578, -.07, 2.179, .033),
             (s*.609, -.096, 2.397, .002), smooth=False)
        tube(gold, (s*.375, -.045, 1.89, .12), (s*.39, -.051, 1.934, .112))
        tube(fire, (s*.41, -.059, 1.963, .099), (s*.42, -.065, 1.993, .095))
        # Piercing, slanted embers and a scorched tear trail.
        turn = (0, -s*.27, s*.49)
        oval(dark, (s*.193, -.309, 1.672), (.127, .067, .062), turn)
        oval(fire, (s*.193, -.352, 1.67), (.108, .039, .038), turn)
        oval(light, (s*.193, -.388, 1.666), (.016, .014, .037), turn)
        tube(fire, (s*.205, -.354, 1.658, .009), (s*.206, -.354, 1.617, .007),
             (s*.223, -.329, 1.556, .003))
        for i in range(4):
            x = .042 + i*.049
            y = -.542 + i*.029
            tube(ivory, (s*x, y, 1.459, .024), (s*x, y-.006, 1.412, .016),
                 (s*(x-.006), y+.007, 1.369-.049*(i%2), .001))
        before = set(CTX.scene.objects)
        # Talons arcing out from beneath the ears.
        tube(shell, (s*.207, .054, 1.16, .15), (s*.426, .116, 1.125, .112),
             (s*.689, .064, 1.023, .097), (s*.798, -.16, .738, .105),
             (s*.777, -.343, .56, .049), smooth=False)
        tube(fire, (s*.791, -.27, .64, .082), (s*.786, -.29, .614, .074))
        oval(shell, (s*.767, -.36, .531), (.123, .079, .123))
        for i in [-1, 0, 1]:
            x = .771+i*.075
            tube(shell, (s*x, -.387, .511, .042), (s*(x+i*.039), -.433, .387, .032),
                 (s*(x+i*.052), -.516, .264+abs(i)*.046, .002), n=6, smooth=False)
        for j in range(3):
            z = .951-j*.13
            tube(shell, (s*(.682+.042*j), -.105*j, z, .071),
                 (s*(1.045-.063*j), .21-.095*j, z+.2, .001), n=6, smooth=False)
        for obj in set(CTX.scene.objects) - before:
            obj["joint"] = "ArmL" if s > 0 else "ArmR"


def rig_body(body, scale, hip_width=.205):
    """Generate a compact articulated rig after decimation. Keep props rigid."""
    arm = bpy.data.armatures.new('Gait')
    rig = bpy.data.objects.new('Gait', arm)
    CTX.collection.objects.link(rig)
    CTX.view_layer.objects.active = rig
    rig.select_set(True)
    OPS.object.mode_set(mode='EDIT')

    def bone(name, head, tail, parent=None):
        b = arm.edit_bones.new(name)
        b.head = Vector(head)*scale
        b.tail = Vector(tail)*scale
        b.parent = parent
        return b

    root = bone('Base', (0, 0, 1.02), (0, 0, 1.21))
    chest = bone('Chest', (0, 0, 1.04), (0, 0, 1.29), root)
    for s in [-1, 1]:
        side = 'L' if s > 0 else 'R'
        shoulder = 1.50 if body.name == 'Zarzour' else 1.15
        bone('Arm'+side, (s*.23, 0, shoulder), (s*.23, 0, shoulder-.35), chest)
        x = s*hip_width
        hip = bone('Hip'+side, (x, 0, 1.02), (x, 0, .6), root)
        knee = bone('Knee'+side, (x, 0, .6), (x, 0, .156), hip)
        bone('Foot'+side, (x, 0, .156), (x, 0, .012), knee)
    OPS.object.mode_set(mode='OBJECT')
    groups = {b.name: body.vertex_groups.new(name=b.name) for b in arm.bones}
    for v in body.data.vertices:
        z = v.co.z / scale
        # Keep the long toes rigid even where their tips rise past the ankle.
        if z < .30 and v.co.y / scale < -.12:
            z -= min(.17, -v.co.y / scale - .12)
        side = 'L' if v.co.x > 0 else 'R'
        child = 'Foot'+side
        for joint, height, spread in [('Knee'+side, .156, .081),
                                      ('Hip'+side, .6, .102), ('Base', 1.02, .126)]:
            w = max(0, min(1, .5 + (z-height)/(2*spread)))
            if w < 1:
                groups[child].add([v.index], 1-w, 'REPLACE')
                if w:
                    groups[joint].add([v.index], w, 'REPLACE')
                break
            child = joint
        else:
            w = min(1, (z-1.146)/.16)
            if w < 1:
                groups['Base'].add([v.index], 1-w, 'REPLACE')
            groups['Chest'].add([v.index], max(0, w), 'REPLACE')
    # Append accessories only after skinning to avoid attaching rods to legs.
    for part in list(CTX.scene.objects):
        if part.type == 'MESH' and part != body:
            group = part.vertex_groups.new(name=part.get('joint', 'Chest'))
            group.add(list(range(len(part.data.vertices))), 1, 'REPLACE')
            part.select_set(True)
    CTX.view_layer.objects.active = body
    if len(CTX.selected_objects) > 2:
        rig.select_set(False)
        OPS.object.join()
    mod = body.modifiers.new('Gait', 'ARMATURE')
    mod.object = rig
    body.parent = rig
    return rig


def animate(rig, scale, character):
    scene = CTX.scene
    scene.render.fps = 24
    rig.animation_data_create()
    clips = {'Walk': 20, 'Idle': 72, 'Talk': 40}
    if character == 'monster':
        clips['Strike'] = 15
    if character == 'zarzour':
        clips['Recoil'] = 18
    if character != 'fisher':
        clips['Run'] = 13
    if character == 'friend':
        clips.update(Sit=48, SitTalk=40, Jump=12, Fall=14, Land=9)
    for name, end in clips.items():
        if name.startswith('Sit') and character != 'friend':
            continue
        action = bpy.data.actions.new(name=name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(end+1):
            phase = 2*pi*frame/end
            root = rig.pose.bones['Base']
            root.rotation_mode = 'XYZ'
            root.location = (0, 0, 0)
            root.rotation_euler = (0, 0, 0)
            if name in ('Idle', 'Talk', 'Strike', 'Recoil'):
                root.location.y = .003*scale*sin(phase) if character != 'zarzour' else 0
                root.rotation_euler.z = .014*sin(phase)
            elif name.startswith('Sit'):
                root.location.y = -.766*scale
                root.rotation_euler.x = .11+.016*sin(phase)
            elif name in ('Jump', 'Fall', 'Land'):
                amount = sin(phase / 2) if name == 'Land' else 1
                root.location.y = -.072*scale*amount if name == 'Land' else 0
                root.rotation_euler.x = (.11 if name == 'Jump' else -.09)*amount
            else:
                if name == 'Run':
                    root.rotation_euler.x = .12
                root.location.x = .029*scale*cos(phase)
                root.location.y = -.076*scale*cos(phase)**2
                root.rotation_euler.z = -.046*cos(phase)
            # Counter the pelvis on each step. Keep the rod in the same grip
            # and the monster's eyes and halo on the same frame as its face.
            moving = name in ('Walk', 'Run')
            talking = name in ('Talk', 'SitTalk')
            beat = .5 - .5*cos(phase)
            pitch = .035*sin(phase)
            twist = .06*sin(phase)
            lean = .024*sin(phase)
            if moving:
                twist = -.13*cos(phase)
                pitch = .04*sin(phase*2) + (.15 if character == 'monster' else .035)
            elif talking:
                pitch = .13*beat - .06*sin(phase*2)
                twist = .18*sin(phase)
            elif name == 'Strike':
                pitch, twist = .35*beat, -.48*sin(phase)
            elif name == 'Recoil':
                pitch, lean = -.38*beat, .28*beat
            chest = rig.pose.bones['Chest']
            chest.rotation_mode = 'XYZ'
            chest.rotation_euler = (pitch, twist, lean)
            chest.keyframe_insert('rotation_euler', frame=frame)
            root.keyframe_insert('location', frame=frame)
            root.keyframe_insert('rotation_euler', frame=frame)
            for side, s in [('L', 1), ('R', -1)]:
                arm = rig.pose.bones['Arm'+side]
                arm.rotation_mode = 'XYZ'
                reach = .05*sin(phase + s)
                spread = .025
                if moving:
                    reach = s*cos(phase)*(.69 if name == 'Run' else .44)
                    if character == 'monster':
                        reach -= .41
                elif talking:
                    reach = -beat*(.72 if s < 0 else .21)
                    spread = .26*beat
                elif name == 'Strike':
                    reach = -1.55*beat if s > 0 else .5*beat
                elif name == 'Recoil':
                    reach, spread = -1.1*beat, .43*beat
                arm.rotation_euler = (reach, 0, s*spread)
                arm.keyframe_insert('rotation_euler', frame=frame)
                hip = knee = foot = 0
                if name in ('Jump', 'Fall', 'Land'):
                    bend = .43 * amount
                    hip = -bend - (.31*s if name != 'Land' else 0)
                    knee, foot = 2*bend, -bend
                if name in ('Walk', 'Run'):
                    swing = max(0, -s*sin(phase))
                    hip = -.435*s*cos(phase)-.39*swing
                    knee = .81*swing
                    if name == 'Run':
                        hip -= .13*s*cos(phase)+.21*swing
                        knee += .42*swing
                    foot = -hip-knee + .18*swing
                if name.startswith('Sit'):
                    hip, knee, foot = -1.975, .718, .25
                for label, angle in [('Hip', hip), ('Knee', knee), ('Foot', foot)]:
                    joint = rig.pose.bones[label+side]
                    joint.rotation_mode = 'XYZ'
                    joint.rotation_euler.x = angle
                    joint.rotation_euler.y = -.205*s if name.startswith('Sit') and label == 'Hip' else 0
                    joint.keyframe_insert('rotation_euler', frame=frame)
    scene.frame_set(0)


def build_scan(base, name):
    OPS.wm.open_mainfile(filepath=str(base))
    body = bpy.data.objects['body']
    CTX.view_layer.objects.active = body
    body.select_set(True)
    body.name = name.capitalize()
    # Retain the original albedo. Suppress high-frequency normal and metallic
    # maps to avoid speckling and redundant texture payload on mobile.
    source = body.data.materials[0].node_tree.nodes['Image Texture'].image
    source.name = 'Skin'
    source.scale(1024, 1024)
    source.filepath_raw = str(base.parent / 'Skin.jpg')
    source.file_format = 'JPEG'
    source.save()
    source = bpy.data.images.load(source.filepath_raw)
    source.name = 'Skin1024'
    tint = (.27, .16, .35) if name == 'monster' else (1, 1, 1)
    face = mat('Complexion', tint)
    nodes = face.node_tree.nodes
    image = nodes.new('ShaderNodeTexImage')
    image.image = source
    color = image.outputs['Color']
    if name == 'monster':
        mix = nodes.new('ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.blend_type = 'MULTIPLY'
        mix.inputs[0].default_value = 1
        mix.inputs[7].default_value = (*tint, 1)
        face.node_tree.links.new(color, mix.inputs[6])
        color = mix.outputs[2]
    face.node_tree.links.new(color, nodes['Principled BSDF'].inputs['Base Color'])
    body.data.materials[0] = face
    palette()
    if name == 'fisher':
        fisherman()
    if name == 'monster':
        revenant()
    scale = {'fisher': .907, 'monster': 1.19}.get(name, 1)
    OPS.object.select_all(action='SELECT')
    CTX.view_layer.objects.active = body
    for part in CTX.selected_objects:
        part.location *= scale
        part.scale *= scale
    OPS.object.transform_apply(location=True, rotation=True, scale=True)
    return rig_body(body, scale), scale


def build(base, name):
    if name == 'zarzour':
        import runpy
        portrait = runpy.run_path(str(Path(__file__).with_name('zarzour.py')))
        rig, scale = portrait['model'](mat, oval, tube, rig_body)
    else:
        rig, scale = build_scan(base, name)
    animate(rig, scale, name)
    OPS.export_scene.gltf(filepath=str(OUT / (name + '.glb')), export_format='GLB',
                          export_image_format='JPEG', export_animation_mode='ACTIONS',
                          export_frame_range=False, export_force_sampling=True)
    if '--preview' in sys.argv:
        # Render what shipped, including the UVs and image packed in the GLB.
        OPS.wm.read_factory_settings(use_empty=True)
        OPS.import_scene.gltf(filepath=str(OUT / (name + '.glb')))
        render(name)


def render(name):
    scene = CTX.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 660
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('World')
    scene.world.color = (.17, .2, .25)

    def aim(obj):
        obj.rotation_euler = (Vector((0, 0, height))-obj.location).to_track_quat('-Z','Y').to_euler()

    height = 1.5 if name == 'monster' else 1
    for pos, energy, color in [((2,-4,5), 400, (1,.91,.8)), ((-3,-2,2), 160, (.75,.9,1)),
                               ((-1,4,4), 500, (1,.78,.45))]:
        OPS.object.light_add(type='AREA', location=pos)
        lamp = CTX.object
        aim(lamp)
        lamp.data.energy = energy
        lamp.data.shape = 'DISK'
        lamp.data.size = 3
        lamp.data.color = color
    OPS.object.camera_add(location=(1,-6,height))
    cam = CTX.object
    scene.camera = cam
    cam.data.type='ORTHO'
    cam.data.ortho_scale = 2.45 if name == 'fisher' else 2.2 * height
    aim(cam)
    from tempfile import gettempdir
    scene.render.filepath = str(Path(gettempdir()) / (name + '.png'))
    OPS.render.render(write_still=True)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    build(None, 'zarzour')
    if '--zarzour-only' not in sys.argv:
        with TemporaryDirectory() as tmp:
            cache = Path(tmp) / 'scan.blend'
            prepare(cache)
            for character in ['friend', 'fisher', 'monster']:
                build(cache, character)
