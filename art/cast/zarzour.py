"""Zarzour's projected portrait and custom human body. Run via build.py."""
from math import cos, sin, pi, exp
from pathlib import Path
import bpy

ops = bpy.ops
ctx = bpy.context


def surface(name, material, verts, faces, uv=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    ctx.collection.objects.link(obj)
    ctx.view_layer.objects.active = obj
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True
    if uv:
        layer = mesh.uv_layers.new(name='UVMap')
        for loop in mesh.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
    return obj


def loft(name, material, rows, count=32):
    """Taper a garment through a series of horizontal cross-sections."""
    pts, faces = [], []
    for i, (x, y, z, w, d) in enumerate(rows):
        for j in range(count):
            angle = 2*pi*j/count
            pts.append((x+w*sin(angle), y-d*cos(angle), z))
            if i:
                a, b = count*i+j, count*i+(j+1)%count
                faces.append((a-count, b-count, b, a))
    faces.extend([tuple(reversed(range(count))), tuple(range(len(pts)-count, len(pts)))])
    return surface(name, material, pts, faces)


# Portrait landmarks in pixels. Each row defines image Y, skull half-width,
# anterior/posterior extents and X center. The jaw recedes under the chin.
PROFILE = [
    (22, 1, -15, -15, 169), (27, 26, 26, -52, 169),
    (40, 54, 56, -84, 170), (63, 80, 77, -105, 171),
    (102, 96, 94, -121, 172), (123, 101, 93, -125, 172),
    (154, 102, 95, -125, 173), (184, 99, 93, -122, 174),
    (215, 101, 96, -114, 175), (248, 98, 95, -104, 176),
    (265, 96, 97, -94, 177), (291, 88, 98, -71, 178),
    (310, 81, 99, -42, 178), (335, 72, 92, 1, 178),
    (355, 55, 100, 35, 179), (369, 41, 98, 53, 180),
    (376, 23, 94, 72, 180), (378, 1, 84, 83, 180)
]
UNIT = .00131


def sample(y):
    for a, b in zip(PROFILE, PROFILE[1:]):
        if y <= b[0]:
            t = (y-a[0])/(b[0]-a[0])
            return tuple(x+(z-x)*t for x,z in zip(a[1:],b[1:]))


def relief(x, y):
    """Sculpt the eyes, orbital sockets, brow, cheekbones, nose, lips and chin."""
    dx = abs(x-178)

    def bulge(s, t, w, h):
        return exp(-((dx-s)/w)**2 - ((y-t)/h)**2)

    return (13*bulge(47, 166, 36, 12) - 13*bulge(48, 188, 39, 22)
            + 20*bulge(50, 189, 17, 12) + 7*bulge(65, 224, 30, 23)
            + 23*bulge(0, 213, 13, 47) + 27*bulge(0, 244, 18, 12)
            + 14*bulge(20, 247, 10, 9) - 6*bulge(15, 254, 7, 5)
            + 9*bulge(0, 280, 37, 10) + 9*bulge(0, 308, 32, 9)
            - 4*bulge(0, 294, 30, 7) - 6*bulge(44, 292, 11, 16)
            + 8*bulge(0, 350, 29, 17))


def head(texture, hair):
    pts, uv, faces = [], [], []
    segments = 128
    for i, y in enumerate(range(22, 379, 2)):
        radius, front, rear, x0 = sample(y)
        for j in range(segments):
            a = j*2*pi/segments
            x = x0 + radius*sin(a)
            depth = (front+rear)/2 + cos(a)*(front-rear)/2
            u, v = x, y
            if cos(a) >= 0:
                depth += relief(x,y) * min(1, cos(a)*3)
            else:
                # Continue the hair and sideburn color across the occiput.
                w = min(1, -cos(a)*4)
                u, v = (1-w)*u+w*145, (1-w)*v+w*76
            pts.append(((x-175)*UNIT, -.024-depth*UNIT, 1.9-(y-22)*UNIT))
            uv.append((u/320, 1-v/563))
            if i:
                a, b = segments*i+j, segments*i+(j+1)%segments
                faces.append((a-segments, a, b, b-segments))
    face = surface('Zarzour portrait', texture, pts, faces, uv)
    face.data.materials.append(hair)
    for poly in face.data.polygons:
        if (poly.index % segments) in range(segments//4, 3*segments//4):
            poly.material_index = 1


def model(mat, oval, tube, rig_body):
    ops.wm.read_factory_settings(use_empty=True)
    portrait = mat('Zarzour', (1, 1, 1))
    tree = portrait.node_tree
    tex = tree.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(str(Path(__file__).with_name('zarzour.png')))
    tex.image.name = 'Portrait'
    shader = tree.nodes['Principled BSDF']
    shader.inputs['Roughness'].default_value = .91
    shader.inputs['Specular IOR Level'].default_value = .1
    tree.links.new(tex.outputs['Color'], shader.inputs['Base Color'])
    hair = mat('Curls', (.004, .002, .003))
    skin = mat('Umber', (.096, .033, .015))
    ink = mat('Collar', (.008, .006, .009))
    shirt = mat('Vermilion', (.26, .009, .008))
    trim = mat('Woven trim', (.12, .003, .002))
    pants = mat('Indigo', (.018, .021, .031))
    lace = mat('Canvas', (.62, .55, .42))

    # Lower body joins before rigging so the legs and shoes follow the gait.
    for s in [-1, 1]:
        x = s*.11
        body = loft('Trousers', pants, [
            (x, .01,.121,.071,.07), (x, .01,.148,.072,.08), (x, .01,.156,.065,.074),
            (x, .01,.182,.072,.082), (x, .01,.26,.068,.077), (x,.015,.39,.076,.089),
            (x,-.014,.484,.075,.079), (x,-.01,.502,.081,.091), (x,.002,.548,.075,.092),
            (x*.94,0,.738,.091,.114), (x*.79,0,.823,.103,.125), (x*.78,0,.91,.094,.108)
        ])
        loft('Trainer', ink, [(x,-.061,.033,.079,.148), (x,-.065,.08,.077,.145),
                              (x,-.049,.098,.071,.128), (x,.002,.144,.061,.073)])
        loft('Sole', lace, [(x,-.062,0,.078,.146), (x,-.062,.012,.082,.151),
                            (x,-.062,.036,.081,.152), (x,-.062,.041,.078,.147)])
        for i in range(3):
            tube(lace, (x-.036,-.135+.022*i,.105+.008*i,.004),
                 (x,-.143+.022*i,.113+.008*i,.004),
                 (x+.036,-.135+.022*i,.105+.008*i,.004))
    ops.object.select_all(action='SELECT')
    ctx.view_layer.objects.active = body
    ops.object.transform_apply(location=True, rotation=True, scale=True)
    ops.object.join()
    body.name = 'Zarzour'
    head(portrait, hair)
    loft('Neck', skin, [(0,0,1.29,.085,.088), (0,0,1.406,.107,.093),
                        (0,-.01,1.55,.093,.102)])
    loft('Polo', shirt, [
        (0,0,.852,.19,.13), (0,0,.874,.199,.139), (0,0,.903,.19,.132),
        (0,0,.95,.189,.133), (0,0,.973,.196,.142), (0,0,.989,.186,.135),
        (0,0,1.12,.193,.137), (0,0,1.253,.222,.142), (0,0,1.328,.231,.119),
        (0,0,1.36,.183,.109), (0,0,1.408,.097,.08)])
    for s in [-1, 1]:
        oval(skin, (s*.132,-.02,1.646), (.018,.025,.041))
        oval(hair, (s*.12,-.026,1.587), (.023,.05,.053))
        # Triangular black collar points and black shoulder tapes.
        collar = surface('Polo collar', ink, [
            (0,-.148,1.259), (s*.158,-.115,1.256), (s*.176,-.089,1.344),
            (s*.104,-.056,1.418), (s*.073,-.115,1.356)
        ], [(0,1,2,4),(4,2,3)])
        ink.use_backface_culling = False
        tube(ink, (s*.091,-.002,1.397,.027), (s*.178,-.006,1.351,.024),
             (s*.247,-.01,1.332,.023))
        before = set(ctx.scene.objects)
        # Slightly bent elbows, fingertips curled inward.
        tube(shirt, (s*.162,0,1.264,.09), (s*.227,0,1.264,.092),
             (s*.263,.005,1.204,.082), (s*.283,.007,1.117,.075), n=24)
        tube(ink, (s*.28,.006,1.134,.078), (s*.284,.007,1.107,.077), n=24)
        tube(skin, (s*.271,.006,1.141,.065), (s*.296,.005,1.018,.051),
             (s*.307,-.026,.959,.054), (s*.31,-.08,.83,.035), n=20)
        oval(skin, (s*.308,-.085,.797), (.039,.054,.067))
        for i in range(4):
            q = -.131+i*.026
            tube(skin, (s*.309,q,.78,.014), (s*.306,q,.73+.006*i,.012),
                 (s*.28,q,.707+.006*i,.011))
        oval(skin, (s*.288,-.131,.799), (.02,.024,.04), (.5,0,0))
        for obj in set(ctx.scene.objects) - before:
            obj["joint"] = "ArmL" if s > 0 else "ArmR"
    tube(ink, (0,-.14,1.15,.012), (0,-.144,1.26,.012))
    for i in range(3):
        oval(lace, (0,-.155,1.166+i*.036), (.005,.003,.005))
    for i in range(2):
        loft('Waist stripe', trim if i else ink,
             [(0,0,.885+.026*i,.201,.139), (0,0,.903+.026*i,.198,.138)])
    ops.object.select_all(action='SELECT')
    ctx.view_layer.objects.active = body
    ops.object.transform_apply(location=True, rotation=True, scale=True)
    # Normalize the assembled figure about the soles, including accessories.
    top = max(v.co.z for obj in ctx.selected_objects for v in obj.data.vertices)
    factor = 1.8 / top
    for obj in ctx.selected_objects:
        obj.scale *= factor
    ops.object.transform_apply(location=False, rotation=False, scale=True)
    return rig_body(body, .84 * factor, .131), .84 * factor
