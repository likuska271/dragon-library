# v77: boolean union коры энта в Blender.
# Тело — exact boolean частей; ноги — voxel remesh объединённых частей
# (exact схлопывал ноги вариантов 1/2: открытые трубки с каннелюрами
# самопересекаются). Результат заменяет ent*_body/legL/legR в
# assets/forest/bark_baked.bin, остальные меши байт-в-байт как были.
# Части выгружает tests/BakeEntV77.gd в /tmp/v77/parts (bin на время
# выгрузки убрать, иначе энт соберётся из запечённой коры).
import bpy, bmesh, os, glob, struct
from collections import defaultdict

PARTS = "/tmp/v77/parts"
BIN = "/home/hatch/workspace/skycliff-v46/SkyCliff_v21/assets/forest/bark_baked.bin"

def parse_obj(path):
    verts, cols, uvs, faces = [], [], [], []
    for line in open(path):
        p = line.split()
        if not p: continue
        if p[0] == 'v':
            verts.append(tuple(float(x) for x in p[1:4]))
            cols.append(tuple(float(x) for x in p[4:7]) if len(p) >= 7 else (0.9, 0.88, 0.84))
        elif p[0] == 'vt':
            uvs.append((float(p[1]), float(p[2])))
        elif p[0] == 'f':
            idx = [int(t.split('/')[0]) - 1 for t in p[1:4]]
            # Godot CW-outside -> Blender CCW-outside, иначе exact
            # boolean видит объёмы вывернутыми и не объединяет
            faces.append([idx[0], idx[2], idx[1]])
    return verts, cols, uvs, faces

def make_obj(name, path):
    verts, cols, uvs, faces = parse_obj(path)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    if uvs and len(uvs) == len(verts):
        layer = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            layer.data[loop.index].uv = uvs[loop.vertex_index]
    attr = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    for i, c in enumerate(cols):
        attr.data[i].color = (c[0], c[1], c[2], 1.0)
    # dump is triangle soup: weld duplicated verts or boolean solvers choke
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001)
    # v77: трубки открытые; без крышек exact boolean режет таз по
    # кромке торса и подол получается плоским срезом
    bmesh.ops.holes_fill(bm, edges=bm.edges, sides=0)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob

def boolean_union(base, other):
    mod = base.modifiers.new(name="bool", type='BOOLEAN')
    mod.operation = 'UNION'
    mod.solver = 'EXACT'
    mod.object = other
    dg = bpy.context.evaluated_depsgraph_get()
    ev = base.evaluated_get(dg)
    new_me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    old = base.data
    base.data = new_me
    base.modifiers.remove(mod)
    bpy.data.meshes.remove(old)
    bpy.data.objects.remove(other, do_unlink=True)

def components(me):
    parent = list(range(len(me.vertices)))
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for e in me.edges:
        ra, rb = find(e.vertices[0]), find(e.vertices[1])
        if ra != rb: parent[ra] = rb
    comps = defaultdict(list)
    for i in range(len(me.vertices)):
        comps[find(i)].append(i)
    return list(comps.values())

def keep_largest(ob):
    comps = components(ob.data)
    if len(comps) <= 1: return
    comps.sort(key=len, reverse=True)
    drop = set()
    for c in comps[1:]:
        if len(c) < 40: drop.update(c)
        else: print('  KEEP big component', len(c))
    if not drop: return
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in drop], context='VERTS')
    bm.to_mesh(ob.data); bm.free()

def build_group(group):
    files = sorted(glob.glob(os.path.join(PARTS, group, "part*.obj")))
    print(group, "parts", len(files))
    base = make_obj(group, files[0])
    for f in files[1:]:
        boolean_union(base, make_obj(group + "_part", f))
    comps = components(base.data)
    print(group, "verts", len(base.data.vertices), "polys", len(base.data.polygons),
          "components", len(comps), sorted([len(c) for c in comps], reverse=True)[:6])
    return base

def build_leg_voxel(group):
    files = sorted(glob.glob(os.path.join(PARTS, group, "part*.obj")))
    base = make_obj(group, files[0])
    for f in files[1:]:
        other = make_obj(group + "_part", f)
        bpy.ops.object.select_all(action='DESELECT')
        base.select_set(True); other.select_set(True)
        bpy.context.view_layer.objects.active = base
        bpy.ops.object.join()
    mod = base.modifiers.new('remesh', 'REMESH'); mod.mode = 'VOXEL'; mod.voxel_size = 0.016
    dec = base.modifiers.new('dec', 'DECIMATE'); dec.ratio = 0.055
    sm = base.modifiers.new('sm', 'SMOOTH'); sm.factor = 0.35; sm.iterations = 1
    dg = bpy.context.evaluated_depsgraph_get()
    new_me = bpy.data.meshes.new_from_object(base.evaluated_get(dg), depsgraph=dg)
    old = base.data; base.data = new_me; base.modifiers.clear()
    bpy.data.meshes.remove(old)
    comps = components(base.data)
    print(group, "voxel verts", len(base.data.vertices), "polys", len(base.data.polygons),
          "components", len(comps), sorted([len(c) for c in comps], reverse=True)[:4])
    keep_largest(base)
    return base

def mesh_to_godot(ob):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    me.update()
    me.calc_loop_triangles()
    uv_layer = me.uv_layers.active.data if me.uv_layers else None
    verts, normals, uvs, cols, idx = [], [], [], [], []
    keymap = {}
    for tri in me.loop_triangles:
        for li in tri.loops:
            loop = me.loops[li]
            vi = loop.vertex_index
            vco = me.vertices[vi].co  # blender (x, -z_godot, y_godot)
            uv = tuple(uv_layer[li].uv) if uv_layer else ((vco.x - vco.y) * 0.85, vco.z * 0.85)
            key = (vi, round(uv[0], 4), round(uv[1], 4))
            if key not in keymap:
                n = loop.normal
                keymap[key] = len(verts)
                verts.append((vco.x, vco.z, -vco.y))
                # bin convention: normals stored inward, loader flips
                normals.append((-n.x, -n.z, n.y))
                uvs.append(uv)
                # boolean/remesh lose vertex colors -> recolor by height
                gy = vco.z
                if 'leg' in ob.name:
                    r = 0.53 + 0.03 * gy
                else:
                    r = min(0.87, max(0.55, 0.57 + 0.09 * gy))
                moss = max(0.0, n.z) ** 2 * 0.5  # godot normal.y == blender n.z
                cols.append((r - 0.05 * moss, r * 1.02 + 0.05 * moss, r * 0.92 - 0.04 * moss))
            idx.append(keymap[key])
    return verts, normals, uvs, cols, idx

def main():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    results = {}
    for variant in range(3):
        for group in ["body", "legL", "legR"]:
            name = f"ent{variant}_{group}"
            ob = build_leg_voxel(name) if "leg" in group else build_group(name)
            results[name] = mesh_to_godot(ob)
            bpy.data.objects.remove(ob, do_unlink=True)
    data = open(BIN, 'rb').read()
    assert data[:4] == b'SKB1'
    off = 4
    count = struct.unpack_from('<I', data, off)[0]; off += 4
    entries = []
    for m in range(count):
        nlen = struct.unpack_from('<H', data, off)[0]; off += 2
        nm = data[off:off+nlen].decode(); off += nlen
        vc, ic = struct.unpack_from('<II', data, off); off += 8
        blob_len = vc * 12 * 3 + vc * 8 + ic * 4
        blob = data[off:off+blob_len]; off += blob_len
        entries.append((nm, vc, ic, blob))
    out = bytearray(b'SKB1' + struct.pack('<I', count))
    for nm, vc, ic, blob in entries:
        if nm in results:
            verts, normals, uvs, cols, idx = results[nm]
            vc, ic = len(verts), len(idx)
            blob = b''.join([
                struct.pack(f'<{vc*3}f', *[c for v in verts for c in v]),
                struct.pack(f'<{vc*3}f', *[c for v in normals for c in v]),
                struct.pack(f'<{vc*2}f', *[c for v in uvs for c in v]),
                struct.pack(f'<{vc*3}f', *[c for v in cols for c in v]),
                struct.pack(f'<{ic}I', *idx),
            ])
            print("replaced", nm, vc, "verts", ic // 3, "tris")
        nb = nm.encode()
        out += struct.pack('<H', len(nb)) + nb + struct.pack('<II', vc, ic) + blob
    open(BIN, 'wb').write(bytes(out))
    print("BIN WRITTEN", len(out))

main()
