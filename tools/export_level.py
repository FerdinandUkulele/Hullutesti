"""Convert the Unity 2019 build of Big Bayou Boat into Godot-friendly files.

Outputs (into OUT):
  level/level.glb            static scenery (all MeshRenderers that are not gameplay objects)
  props/<name>.glb           gameplay objects (boat, winch, cargo) centred at their own origin
  terrain/<name>.png         baked terrain colour texture
  terrain/<name>.bin         float32 heightmap (row-major, Godot axes)
  trees/<proto>.glb          tree prototype meshes
  level.json                 terrains, tree instances, spawns, lights, sounds, fires, render settings

Coordinate conversion: Unity is left-handed (+Z forward); glTF/Godot are right-handed.
We mirror Z: p_godot = (x, y, -z). Matrices are conjugated by S = diag(1,1,-1),
mesh vertices/normals get z negated and triangle winding is reversed.
"""
import json, math, os, re, struct, sys
import numpy as np
import UnityPy
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
env = UnityPy.load(SRC)
level = [f for n, f in env.files.items() if n.endswith("level1")][0]

S = np.diag([1.0, 1.0, -1.0, 1.0])

# Objects that become gameplay props instead of static scenery.
# name regex -> prop id
PROP_RULES = [
    (r"^Riverboat_Main 2$", "riverboat"),
    (r"^Winch( \(\d+\))?$", "winch"),
    (r"^Winch2\(Jemmattu\)$", None),          # stashed/unused in the original: drop
    (r"^FPSController$", None),               # player: recreated in Godot
    (r"^Boxi( \(\d+\))?$", "crate"),
    (r"^Box1( \(\d+\))?$", "crate_small"),
    (r"^BarrelPlaceholder$", "barrel"),
    (r"^Barrel[12]$", "barrel"),
    (r"^DeadTree( \(\d+\))?$", "log"),
    (r"^arkku$", "treasure"),
]
TOP_LEVEL_ONLY = {"winch", "riverboat"}
SKIP_NAMES = re.compile(r"^(Vesi|Vedenpohja|Camera|Main Camera|FirstPersonCharacter)$")


# ---------------------------------------------------------------- helpers
def quat_to_mat(q):
    x, y, z, w = q.x, q.y, q.z, q.w
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
        [0, 0, 0, 1]])


def local_mat(t):
    p, r, s = t.m_LocalPosition, t.m_LocalRotation, t.m_LocalScale
    T = np.eye(4); T[:3, 3] = [p.x, p.y, p.z]
    return T @ quat_to_mat(r) @ np.diag([s.x, s.y, s.z, 1.0])


_world_cache = {}
def world_mat(t):
    key = t.object_reader.path_id
    if key not in _world_cache:
        m = local_mat(t)
        if t.m_Father.path_id:
            m = world_mat(t.m_Father.read()) @ m
        _world_cache[key] = m
    return _world_cache[key]


def to_godot(m):
    return S @ m @ S


def components(go):
    out = {}
    for c in go.m_Component:
        p = c.component if hasattr(c, "component") else c
        try:
            co = p.read()
        except Exception:
            continue
        out.setdefault(co.object_reader.type.name, []).append(co)
    return out


def active_in_hierarchy(t):
    while t:
        if not t.m_GameObject.read().m_IsActive:
            return False
        t = t.m_Father.read() if t.m_Father.path_id else None
    return True


def safe(n):
    return re.sub(r"[^\w\-]+", "_", n).strip("_") or "x"


def col(c):
    return [round(c.r, 4), round(c.g, 4), round(c.b, 4), round(c.a, 4)]


# ---------------------------------------------------------------- glTF writer
class GLB:
    def __init__(self):
        self.g = {"asset": {"version": "2.0", "generator": "bayou-export"}, "scenes": [{"nodes": []}],
                  "scene": 0, "nodes": [], "meshes": [], "materials": [], "textures": [], "images": [],
                  "samplers": [{"wrapS": 10497, "wrapT": 10497, "magFilter": 9729, "minFilter": 9987}],
                  "accessors": [], "bufferViews": [], "buffers": [],
                  "extensionsUsed": ["KHR_texture_transform"]}
        self.bin = bytearray()
        self.mesh_ids, self.mat_ids, self.img_ids = {}, {}, {}

    def _view(self, data, target=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin); self.bin += data
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target: v["target"] = target
        self.g["bufferViews"].append(v)
        return len(self.g["bufferViews"]) - 1

    def _acc(self, arr, typ, comp=5126, target=34962, minmax=False):
        arr = np.ascontiguousarray(arr)
        a = {"bufferView": self._view(arr.tobytes(), target), "componentType": comp,
             "count": int(arr.shape[0]), "type": typ}
        if minmax:
            a["min"] = arr.min(0).tolist(); a["max"] = arr.max(0).tolist()
        self.g["accessors"].append(a)
        return len(self.g["accessors"]) - 1

    def image(self, key, pil_img, max_size=2048):
        if key in self.img_ids:
            return self.img_ids[key]
        img = pil_img
        if max(img.size) > max_size:
            img.thumbnail((max_size, max_size))
        import io
        b = io.BytesIO()
        has_alpha = img.mode == "RGBA" and img.getextrema()[3][0] < 250
        img.convert("RGBA" if has_alpha else "RGB").save(b, "PNG", optimize=True)
        self.g["images"].append({"bufferView": self._view(b.getvalue()), "mimeType": "image/png"})
        self.g["textures"].append({"sampler": 0, "source": len(self.g["images"]) - 1})
        self.img_ids[key] = (len(self.g["textures"]) - 1, has_alpha)
        return self.img_ids[key]

    def material(self, mat):
        if mat is None:
            key = "default"
        else:
            key = mat.object_reader.path_id
        if key in self.mat_ids:
            return self.mat_ids[key]
        m = {"name": "default", "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.85}}
        if mat is not None:
            m["name"] = mat.m_Name
            props = mat.m_SavedProperties
            colors = {k: v for k, v in props.m_Colors}
            floats = {k: v for k, v in props.m_Floats}
            texs = {k: v for k, v in props.m_TexEnvs}
            c = colors.get("_Color")
            if c is not None:
                m["pbrMetallicRoughness"]["baseColorFactor"] = [min(1, max(0, x)) for x in col(c)]
            m["pbrMetallicRoughness"]["metallicFactor"] = float(min(1, floats.get("_Metallic", 0.0)))
            m["pbrMetallicRoughness"]["roughnessFactor"] = float(1 - min(1, floats.get("_Glossiness", 0.15)))
            te = texs.get("_MainTex")
            if te is not None and te.m_Texture.path_id:
                try:
                    tex = te.m_Texture.read()
                    if tex.object_reader.type.name == "Texture2D":
                        ti, alpha = self.image(tex.object_reader.path_id, tex.image)
                        info = {"index": ti}
                        if (te.m_Scale.x, te.m_Scale.y) != (1, 1) or (te.m_Offset.x, te.m_Offset.y) != (0, 0):
                            info["extensions"] = {"KHR_texture_transform": {
                                "scale": [te.m_Scale.x, te.m_Scale.y], "offset": [te.m_Offset.x, te.m_Offset.y]}}
                        m["pbrMetallicRoughness"]["baseColorTexture"] = info
                        mode = floats.get("_Mode", 0)
                        if alpha and mode in (1,):
                            m["alphaMode"] = "MASK"; m["alphaCutoff"] = float(floats.get("_Cutoff", 0.5))
                        elif alpha and mode in (2, 3):
                            m["alphaMode"] = "BLEND"
                except Exception as e:
                    print("  tex fail", mat.m_Name, e)
            if "leaf" in mat.m_Name.lower() or "lehti" in mat.m_Name.lower():
                m["doubleSided"] = True
        self.g["materials"].append(m)
        self.mat_ids[key] = len(self.g["materials"]) - 1
        return self.mat_ids[key]

    def mesh(self, umesh, mats):
        key = (umesh.object_reader.path_id, tuple(self.material(x) for x in mats))
        if key in self.mesh_ids:
            return self.mesh_ids[key]
        from UnityPy.helpers.MeshHelper import MeshHandler
        h = MeshHandler(umesh); h.process()
        if not h.m_Vertices:
            self.mesh_ids[key] = None; return None
        nv = h.m_VertexCount
        V = np.array(h.m_Vertices, np.float32).reshape(nv, -1)[:, :3].copy(); V[:, 2] *= -1
        prims_attr = {"POSITION": self._acc(V, "VEC3", minmax=True)}
        Nraw = np.array(h.m_Normals, np.float32).reshape(-1) if h.m_Normals else np.zeros(0)
        if Nraw.size and Nraw.size % nv == 0 and Nraw.size // nv >= 3:
            N = Nraw.reshape(nv, -1)[:, :3].copy(); N[:, 2] *= -1
            n = np.linalg.norm(N, axis=1, keepdims=True); n[n == 0] = 1
            prims_attr["NORMAL"] = self._acc(N / n, "VEC3")
        if h.m_UV0:
            UV = np.array(h.m_UV0, np.float32).reshape(nv, -1)[:, :2].copy(); UV[:, 1] = 1 - UV[:, 1]
            prims_attr["TEXCOORD_0"] = self._acc(UV, "VEC2")
        prims = []
        for i, tris in enumerate(h.get_triangles()):
            if not tris:
                continue
            I = np.array(tris, np.uint32)[:, [0, 2, 1]].reshape(-1)
            mi = self.material(mats[min(i, len(mats) - 1)] if mats else None)
            prims.append({"attributes": prims_attr,
                          "indices": self._acc(I, "SCALAR", 5125, 34963), "material": mi})
        if not prims:
            self.mesh_ids[key] = None; return None
        self.g["meshes"].append({"name": umesh.m_Name, "primitives": prims})
        self.mesh_ids[key] = len(self.g["meshes"]) - 1
        return self.mesh_ids[key]

    def image_material(self, name, pil_img, max_size=2048):
        ti, _ = self.image(("img", name), pil_img, max_size)
        self.g["materials"].append({"name": name, "pbrMetallicRoughness": {
            "baseColorTexture": {"index": ti}, "metallicFactor": 0.0, "roughnessFactor": 0.95}})
        return len(self.g["materials"]) - 1

    def raw_mesh(self, name, V, N, UV, I, mat_index):
        acc = {"POSITION": self._acc(V.astype(np.float32), "VEC3", minmax=True),
               "NORMAL": self._acc(N.astype(np.float32), "VEC3"),
               "TEXCOORD_0": self._acc(UV.astype(np.float32), "VEC2")}
        self.g["meshes"].append({"name": name, "primitives": [
            {"attributes": acc, "indices": self._acc(I.astype(np.uint32), "SCALAR", 5125, 34963),
             "material": mat_index}]})
        return len(self.g["meshes"]) - 1

    def node(self, name, mesh=None, matrix=None, parent=None):
        n = {"name": name}
        if mesh is not None: n["mesh"] = mesh
        if matrix is not None and not np.allclose(matrix, np.eye(4)):
            n["matrix"] = [float(x) for x in matrix.T.reshape(-1)]
        self.g["nodes"].append(n)
        idx = len(self.g["nodes"]) - 1
        if parent is None:
            self.g["scenes"][0]["nodes"].append(idx)
        else:
            self.g["nodes"][parent].setdefault("children", []).append(idx)
        return idx

    def save(self, path):
        for k in ("materials", "textures", "images", "samplers", "meshes"):
            if not self.g[k]:
                self.g.pop(k)
        if "textures" not in self.g:
            self.g.pop("extensionsUsed", None)
        while len(self.bin) % 4:
            self.bin.append(0)
        self.g["buffers"] = [{"byteLength": len(self.bin)}]
        js = json.dumps(self.g, separators=(",", ":")).encode()
        js += b" " * ((4 - len(js) % 4) % 4)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(self.bin)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
            f.write(struct.pack("<II", len(self.bin), 0x004E4942)); f.write(self.bin)


def renderer_mesh(comps):
    mf, mr = comps.get("MeshFilter"), comps.get("MeshRenderer")
    if not mf or not mr or not mr[0].m_Enabled or not mf[0].m_Mesh.path_id:
        return None, None
    mats = []
    for pm in mr[0].m_Materials:
        try:
            mats.append(pm.read() if pm.path_id else None)
        except Exception:
            mats.append(None)
    return mf[0].m_Mesh.read(), mats


def add_subtree(glb, t, root_inv, parent=None):
    """Add transform t (and its children) to glb, relative to root_inv (Unity space)."""
    go = t.m_GameObject.read()
    if not go.m_IsActive or SKIP_NAMES.match(go.m_Name):
        return
    rel = to_godot(root_inv @ world_mat(t)) if parent is None else to_godot(local_mat(t))
    comps = components(go)
    mesh, mats = renderer_mesh(comps)
    mi = glb.mesh(mesh, mats) if mesh is not None else None
    idx = glb.node(go.m_Name, mi, rel, parent)
    for c in t.m_Children:
        add_subtree(glb, c.read(), root_inv, idx)


# ---------------------------------------------------------------- walk the scene
transforms = [o.read() for o in level.objects.values() if o.type.name == "Transform"]
roots = [t for t in transforms if not t.m_Father.path_id]
data = {"water_level": 50.0, "terrains": [], "props": [], "lights": [], "sounds": [], "fires": [],
        "spawns": {}, "trees": [], "render": {}}

static = GLB()
terrain_glb = GLB()
prop_glbs = {}
skipped_props = set()


def classify(name):
    for rx, pid in PROP_RULES:
        if re.match(rx, name):
            return True, pid
    return False, None


def rec(t, parent_node):
    go = t.m_GameObject.read()
    if not go.m_IsActive:
        return
    name = go.m_Name
    W = to_godot(world_mat(t))
    is_prop, pid = classify(name)
    comps = components(go)

    # metadata regardless of renderer
    for L in comps.get("Light", []):
        if L.m_Enabled:
            fwd = W[:3, :3] @ np.array([0, 0, -1.0])
            data["lights"].append({"type": ["spot", "directional", "point", "area"][L.m_Type] if L.m_Type < 4 else "point",
                                   "pos": W[:3, 3].round(3).tolist(), "dir": fwd.round(4).tolist(),
                                   "color": col(L.m_Color), "intensity": L.m_Intensity, "range": L.m_Range,
                                   "shadows": L.m_Shadows.m_Type != 0})
    for A in comps.get("AudioSource", []):
        if A.m_Enabled and A.m_audioClip.path_id and A.m_PlayOnAwake:
            try:
                clip = A.m_audioClip.read().m_Name
            except Exception:
                clip = None
            if clip and name not in ("FPSController",) and "Riverboat" not in name and name != "Audio Source":
                data["sounds"].append({"name": name, "clip": clip, "pos": W[:3, 3].round(2).tolist(),
                                       "volume": A.m_Volume, "loop": bool(A.Loop), "max_distance": A.MaxDistance,
                                       "spatial": True})
            elif clip and name == "Audio Source" and not t.m_Father.path_id:
                data["sounds"].append({"name": "music", "clip": clip, "volume": A.m_Volume, "loop": True,
                                       "spatial": False})
    if name.startswith("Fire") and comps.get("ParticleSystem"):
        data["fires"].append(W[:3, 3].round(2).tolist())
    if name == "FPSController":
        data["spawns"]["player"] = {"pos": W[:3, 3].round(3).tolist()}
    for T in comps.get("Terrain", []):
        if export_terrain(T, W, name) is False:
            return  # duplicate terrain: skip it and its (duplicated) children
    if is_prop and pid in TOP_LEVEL_ONLY and t.m_Father.path_id:
        is_prop = False

    if is_prop:
        if pid is None:
            return
        # store instance + build prop glb once (first instance defines geometry)
        p = W[:3, 3]
        basis = W[:3, :3]
        if any(q["type"] == pid and np.allclose(q["pos"], p.round(3), atol=0.05) for q in data["props"]):
            return
        model = pid if pid in TOP_LEVEL_ONLY or pid == "treasure" else pid + "_" + safe(re.sub(r" \(\d+\)$", "", name)).lower()
        data["props"].append({"type": pid, "model": model, "name": name, "pos": p.round(3).tolist(),
                              "basis": basis.round(5).T.reshape(-1).tolist()})
        if model not in prop_glbs:
            g = GLB()
            add_subtree(g, t, np.linalg.inv(world_mat(t)))
            prop_glbs[model] = g
            if pid == "riverboat":
                extra_boat_info(t)
            if pid == "winch":
                extra_winch_info(t)
        return

    if SKIP_NAMES.match(name):
        return
    mesh, mats = renderer_mesh(comps)
    mi = static.mesh(mesh, mats) if mesh is not None else None
    node = None
    if mi is not None:
        node = static.node(name, mi, W)
    for c in t.m_Children:
        rec(c.read(), node)


def extra_boat_info(t):
    inv = np.linalg.inv(world_mat(t))
    info = {"children": {}, "colliders": []}
    def walk(tt):
        go = tt.m_GameObject.read()
        rel = to_godot(inv @ world_mat(tt))
        info["children"][go.m_Name] = rel[:3, 3].round(3).tolist()
        for bc in components(go).get("BoxCollider", []):
            if not bc.m_Enabled: continue
            c = bc.m_Center; s = bc.m_Size
            M = rel @ np.diag([1, 1, 1, 1.0])
            centre = (rel @ np.array([c.x, c.y, -c.z, 1]))[:3]
            sc = np.linalg.norm(rel[:3, :3], axis=0)
            info["colliders"].append({"center": centre.round(3).tolist(),
                                      "size": (np.abs([s.x, s.y, s.z]) * sc).round(3).tolist(),
                                      "basis": (rel[:3, :3] / sc).round(5).T.reshape(-1).tolist()})
        for c in tt.m_Children:
            walk(c.read())
    walk(t)
    rb = components(t.m_GameObject.read()).get("Rigidbody")
    if rb:
        info["mass"] = rb[0].m_Mass; info["drag"] = rb[0].m_Drag; info["angular_drag"] = rb[0].m_AngularDrag
    data["boat"] = info


def extra_winch_info(t):
    inv = np.linalg.inv(world_mat(t))
    info = {}
    def walk(tt):
        go = tt.m_GameObject.read()
        info[go.m_Name] = to_godot(inv @ world_mat(tt))[:3, 3].round(3).tolist()
        for c in tt.m_Children:
            walk(c.read())
    walk(t)
    data["winch"] = info


# ---------------------------------------------------------------- terrain
def tex_array(tex, size=None):
    im = tex.image.convert("RGB")
    if size: im = im.resize(size)
    return np.asarray(im, np.float32) / 255.0


_terrain_seen = set()
def export_terrain(T, W, objname):
    key = (T.m_TerrainData.path_id, tuple(W[:3, 3].round(1)))
    if key in _terrain_seen:  # the original scene has an exact duplicate terrain
        print("  skip duplicate terrain", objname); return False
    _terrain_seen.add(key)
    td = T.m_TerrainData.read()
    hm = td.m_Heightmap
    res = hm.m_Width
    H = np.array(hm.m_Heights, np.float32).reshape(res, res) / 32766.0 * hm.m_Scale.y  # [z][x] unity
    size_x = hm.m_Scale.x * (res - 1); size_z = hm.m_Scale.z * (res - 1)
    origin = W[:3, 3]  # godot coords of unity terrain corner (x, y, -z)
    # Unity terrain spans +x and +z from its corner; in Godot that's +x and -z.
    # Flip rows so row 0 is the most negative Godot z (= Unity max z).
    Hg = H[::-1, :].copy()
    name = safe(td.m_Name) + f"_{len(data['terrains'])}"
    os.makedirs(os.path.join(OUT, "terrain"), exist_ok=True)
    Hg.astype("<f4").tofile(os.path.join(OUT, "terrain", name + ".bin"))
    entry = {"name": name, "object": objname, "resolution": res, "size": [size_x, size_z],
             "origin": [float(origin[0]), float(origin[1]), float(origin[2] - size_z)],
             "max_height": hm.m_Scale.y}
    # --- baked colour from splat layers
    sd = td.m_SplatDatabase
    outer = objname.startswith("Terrain_(")
    bake = 512 if outer else 2048
    try:
        layers = [L.read() for L in sd.m_TerrainLayers]
        alphas = [a.read() for a in sd.m_AlphaTextures]
        # resize each channel separately: PIL premultiplies alpha when resizing RGBA.
        weights = np.stack([np.asarray(ch.resize((bake, bake), Image.BILINEAR), np.float32) / 255.0
                            for a in alphas for ch in a.image.convert("RGBA").split()], axis=2)[:, :, :len(layers)]
        # alpha maps: image row 0 is unity z=0 after PIL flip? Unity textures are bottom-up; UnityPy flips to top-down.
        # so image row 0 = unity max z = godot most negative z -> matches our layout.
        out = np.zeros((bake, bake, 3), np.float32)
        yy, xx = np.mgrid[0:bake, 0:bake].astype(np.float32)
        wx = xx / (bake - 1) * size_x; wz = (bake - 1 - yy) / (bake - 1) * size_z
        for li, L in enumerate(layers):
            w = weights[:, :, li:li + 1]
            if w.max() < 0.003: continue
            tex = L.m_DiffuseTexture.read()
            ta = tex_array(tex)
            th, tw = ta.shape[:2]
            u = ((wx / L.m_TileSize.x + L.m_TileOffset.x) % 1.0) * (tw - 1)
            v = (1 - ((wz / L.m_TileSize.y + L.m_TileOffset.y) % 1.0)) * (th - 1)
            out += w * ta[v.astype(int), u.astype(int)]
        tot = weights.sum(2, keepdims=True); tot[tot < 1e-3] = 1
        out /= tot
        Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "terrain", name + ".png"))
        entry["texture"] = f"terrain/{name}.png"
    except Exception as e:
        print("  splat bake failed", name, e)
    # --- trees
    protos = []
    for p in td.m_DetailDatabase.m_TreePrototypes:
        try:
            pf = p.prefab.read() if hasattr(p, "prefab") else p.m_Prefab.read()
        except Exception:
            protos.append(None); continue
        pname = safe(pf.m_Name)
        if not os.path.exists(os.path.join(OUT, "trees", pname + ".glb")):
            g = GLB()
            tr = components(pf)["Transform"][0]
            add_subtree(g, tr, np.linalg.inv(world_mat(tr)))
            g.save(os.path.join(OUT, "trees", pname + ".glb"))
        protos.append(pname)
    trees = {}
    for ti in td.m_DetailDatabase.m_TreeInstances:
        pn = protos[ti.index] if ti.index < len(protos) else None
        if not pn: continue
        px = origin[0] + ti.position.x * size_x
        py = origin[1] + ti.position.y * hm.m_Scale.y
        pz = origin[2] - ti.position.z * size_z
        trees.setdefault(pn, []).append([round(px, 2), round(py, 2), round(pz, 2),
                                         round(-ti.rotation, 3), round(ti.widthScale, 3), round(ti.heightScale, 3)])
    for pn, inst in trees.items():
        data["trees"].append({"prototype": pn, "terrain": name, "instances": inst})
    # --- render mesh (downsampled grid) into terrain.glb
    step = 4 if outer else 2
    Hs = Hg[::step, ::step]; n = Hs.shape[0]
    xs = np.linspace(0, size_x, n); zs = np.linspace(0, size_z, n)
    X, Z = np.meshgrid(xs, zs)
    V = np.stack([X + entry["origin"][0], Hs + entry["origin"][1], Z + entry["origin"][2]], -1).reshape(-1, 3)
    gz, gx = np.gradient(Hs, zs, xs)
    N = np.stack([-gx, np.ones_like(Hs), -gz], -1); N /= np.linalg.norm(N, axis=2, keepdims=True)
    UV = np.stack([X / size_x, Z / size_z], -1).reshape(-1, 2)
    idx = np.arange(n * n).reshape(n, n)
    a, b, c, d = idx[:-1, :-1], idx[:-1, 1:], idx[1:, :-1], idx[1:, 1:]
    I = np.stack([a, c, b, b, c, d], -1).reshape(-1)   # CCW seen from +Y (normal = (b-a)x(c-a) points up)
    tex_path = os.path.join(OUT, "terrain", name + ".png")
    if os.path.exists(tex_path):
        mat = terrain_glb.image_material(name, Image.open(tex_path).convert("RGB"), 2048 if not outer else 512)
    else:
        mat = None
    if mat is None:
        terrain_glb.g["materials"].append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [0.3, 0.4, 0.25, 1]}})
        mat = len(terrain_glb.g["materials"]) - 1
    mi = terrain_glb.raw_mesh(name, V, N.reshape(-1, 3), UV, I, mat)
    terrain_glb.node(name, mi)
    data["terrains"].append(entry)
    print(f"  terrain {name}: res {res}, size {size_x:.0f}x{size_z:.0f}, trees {sum(len(v) for v in trees.values())}")


for r in sorted(roots, key=lambda t: t.m_GameObject.read().m_Name):
    rec(r, None)

# render settings
for o in level.objects.values():
    if o.type.name == "RenderSettings":
        rs = o.read()
        data["render"] = {"fog": bool(rs.m_Fog), "fog_color": col(rs.m_FogColor), "fog_density": rs.m_FogDensity,
                          "ambient_sky": col(rs.m_AmbientSkyColor), "ambient_equator": col(rs.m_AmbientEquatorColor),
                          "ambient_ground": col(rs.m_AmbientGroundColor)}

static.save(os.path.join(OUT, "level", "level.glb"))
terrain_glb.save(os.path.join(OUT, "terrain", "terrain.glb"))
for pid, g in prop_glbs.items():
    g.save(os.path.join(OUT, "props", pid + ".glb"))
with open(os.path.join(OUT, "level.json"), "w") as f:
    json.dump(data, f, indent=1)
print("static meshes:", len(static.g.get("meshes", [])), "nodes:", len(static.g["nodes"]))
print("props:", {k: sum(1 for p in data["props"] if p["model"] == k) for k in prop_glbs})
print("lights", len(data["lights"]), "sounds", len(data["sounds"]), "fires", len(data["fires"]),
      "tree groups", len(data["trees"]), "spawn", data["spawns"])
