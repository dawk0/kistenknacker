"""Procedural crate model generator for Kistenknacker (Blender 5.x, headless).

Run:  blender --background --factory-startup --python tools/blender/build_crates.py
Outputs 25 GLB models + manifest.json into assets/crates/.
Every model is normalized to max extent 2.0, centered at origin.
Front face of every crate points to Blender -Y (= Godot +Z after glTF Y-up conversion).
"""
import bpy
import bmesh
import json
import math
import os
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "crates")
PI = math.pi

# ---------------------------------------------------------------------------
# Colour helpers
# ---------------------------------------------------------------------------

def _lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def col(hexstr: str):
    h = hexstr.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return (_lin(r), _lin(g), _lin(b), 1.0)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_MATS = {}


def M(name: str, hexcol: str, rough: float = 0.22, metal: float = 0.0, emis: float = 0.0):
    if name in _MATS:
        return _MATS[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = mat.node_tree.nodes.get("Principled BSDF")
    c = col(hexcol)
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = 0.6
    if emis > 0.0:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = emis
    _MATS[name] = mat
    return mat


# ---------------------------------------------------------------------------
# Primitive builders (all return the created object)
# ---------------------------------------------------------------------------

def _finish_obj(o, name, mat, bevel=0.0):
    o.name = name
    bpy.context.view_layer.objects.active = o
    if bevel > 0.0:
        mod = o.modifiers.new("bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
        mod.angle_limit = math.radians(40)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    o.data.materials.append(mat)
    return o


def box(name, loc, size, mat, bevel=0.035, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bv = min(bevel, min(size) * 0.28) if bevel > 0 else 0.0
    return _finish_obj(o, name, mat, bv)


def cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), verts=24, bevel=0.015):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish_obj(o, name, mat, bevel)


def cone(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=16, bevel=0.012):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish_obj(o, name, mat, bevel)


def sphere(name, loc, radius, mat, scale=(1, 1, 1), segs=20, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish_obj(o, name, mat, 0.0)


def torus(name, loc, major, minor, mat, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=28, minor_segments=10,
                                     location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish_obj(o, name, mat, 0.0)


def star(name, loc, r_out, r_in, depth, mat, rot=(0, 0, 0)):
    """5-point star prism in the XZ plane (front faces -Y), thickness along Y."""
    pts = []
    for i in range(10):
        a = PI / 2 + i * PI / 5.0
        r = r_out if i % 2 == 0 else r_in
        pts.append((r * math.cos(a), r * math.sin(a)))
    verts = [(x, -depth / 2.0, z) for x, z in pts] + [(x, depth / 2.0, z) for x, z in pts]
    verts += [(0, -depth / 2.0, 0), (0, depth / 2.0, 0)]
    cf, cb = 20, 21
    faces = []
    for i in range(10):
        j = (i + 1) % 10
        faces.append((cf, i, j))
        faces.append((cb, 10 + j, 10 + i))
        faces.append((i, 10 + i, 10 + j, j))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    o.data.materials.append(mat)
    return o


def disc_face(name, loc, radius, depth, mat, rot=None):
    """Flat cylinder with its axis along Y (facing front/back)."""
    return cyl(name, loc, radius, depth, mat, rot=rot if rot is not None else (PI / 2, 0, 0))


def band_wrap(name, center, size, thickness, mat, axis="z"):
    """Ribbon band wrapping around the crate along one axis (slightly larger than crate)."""
    sx, sy, sz = size
    cx, cy, cz = center
    if axis == "z":
        return box(name, (cx, cy, cz), (thickness, sy + 0.06, sz + 0.06), mat, bevel=0.015)
    if axis == "x":
        return box(name, (cx, cy, cz), (sx + 0.06, thickness, sz + 0.06), mat, bevel=0.015)
    return box(name, (cx, cy, cz), (sx + 0.06, sy + 0.06, thickness), mat, bevel=0.015)


def bowl_hat(name_prefix, base_center, base_radius, height, hat_col, trim_col):
    """Santa hat: brim (torus) + bent cone + pompom. base_center = (x, y, z) of hat base."""
    bx, by, bz = base_center
    torus(name_prefix + "_brim", (bx, by, bz + 0.04), base_radius, base_radius * 0.24, trim_col, rot=(0, 0, 0))
    # cone leaning to the right
    cone(name_prefix + "_cone", (bx - base_radius * 0.22, by, bz + height * 0.46), base_radius * 0.86, 0.02, height, hat_col,
         rot=(0, math.radians(-24), 0), verts=20, bevel=0.01)
    # top ball at bent tip
    tipx = bx - base_radius * 0.22 - math.sin(math.radians(24)) * height * 0.5 * 1.05
    tipz = bz + height * 0.46 + math.cos(math.radians(24)) * height * 0.5
    sphere(name_prefix + "_pom", (tipx, by, tipz), base_radius * 0.28, trim_col)


def cross_emblem(name_prefix, center, arm_len, arm_w, depth, mat):
    """Plus/cross emblem facing -Y at center (x, y, z)."""
    cx, cy, cz = center
    box(name_prefix + "_v", (cx, cy, cz), (arm_w, depth, arm_len), mat, bevel=depth * 0.4)
    box(name_prefix + "_h", (cx, cy, cz), (arm_len, depth, arm_w), mat, bevel=depth * 0.4)


# ---------------------------------------------------------------------------
# 1..25 crate builders — all centered near origin; normalized in finish().
# ---------------------------------------------------------------------------

def b_present():
    """Present: candy-pink box, overhanging lid, crossing ribbons, big bow."""
    W, D, H = 1.42, 1.30, 1.02
    pink = M("body", "#ff5fa8")
    lidc = M("lid", "#ff8fc8")
    ribbon = M("ribbon", "#fff3d6", rough=0.16)
    gold = M("gold", "#ffd24a", rough=0.18, metal=0.6)
    box("body", (0, 0, 0), (W, D, H), pink, bevel=0.07)
    box("lid", (0, 0, H / 2 + 0.17), (W + 0.14, D + 0.14, 0.36), lidc, bevel=0.07)
    top = H / 2 + 0.37
    # ribbon bands crossing over the lid and down all four sides
    band_wrap("rib_lid_y", (0, 0, H / 2 + 0.17), (W + 0.14, D + 0.14, 0.36), 0.22, ribbon, "z")
    box("rib_x_a", (0, D / 2 + 0.055, 0.0), (0.22, 0.05, H + 0.06), ribbon, bevel=0.01)
    box("rib_x_b", (0, -D / 2 - 0.055, 0.0), (0.22, 0.05, H + 0.06), ribbon, bevel=0.01)
    box("rib_y_a", (W / 2 + 0.055, 0, 0.0), (0.05, 0.22, H + 0.06), ribbon, bevel=0.01)
    box("rib_y_b", (-W / 2 - 0.055, 0, 0.0), (0.05, 0.22, H + 0.06), ribbon, bevel=0.01)
    # belt around lid
    box("rib_belt", (0, 0, H / 2 + 0.17), (W + 0.18, 0.20, 0.38), ribbon, bevel=0.02)
    box("rib_belt2", (0, 0, H / 2 + 0.17), (0.20, D + 0.18, 0.38), ribbon, bevel=0.02)
    # bow: two loops + knot + tails
    torus("bow_l", (-0.27, 0, top + 0.16), 0.24, 0.085, ribbon, rot=(PI / 2, 0, 0.45), scale=(1.0, 1.0, 1.0))
    torus("bow_r", (0.27, 0, top + 0.16), 0.24, 0.085, ribbon, rot=(PI / 2, 0, -0.45))
    sphere("bow_knot", (0, 0, top + 0.10), 0.14, gold)
    box("tail_l", (-0.20, 0, top + 0.05), (0.42, 0.14, 0.05), ribbon, rot=(0, 0.45, 0))
    box("tail_r", (0.20, 0, top + 0.05), (0.42, 0.14, 0.05), ribbon, rot=(0, -0.45, 0))
    # little candies stuck on front
    for i, (x, c) in enumerate([(-0.44, "#ffd93d"), (0.44, "#5fe08a")]):
        m = M("dot%d" % i, c, rough=0.15)
        sphere("candy%d" % i, (x, -D / 2 - 0.02, -0.22), 0.085, m)


def b_santa():
    W, D, H = 1.40, 1.22, 1.02
    red = M("body", "#e6203a")
    white = M("fur", "#fff5f0", rough=0.35)
    gold = M("gold", "#ffd24a", rough=0.18, metal=0.6)
    box("body", (0, 0, 0), (W, D, H), red, bevel=0.06)
    box("fur_band", (0, 0, H / 2 - 0.08), (W + 0.07, D + 0.07, 0.22), white, bevel=0.08)
    box("belt", (0, 0, -0.06), (W + 0.05, D + 0.05, 0.16), M("belt", "#241a1a", rough=0.3), bevel=0.02)
    box("buckle_o", (0, -D / 2 - 0.035, -0.06), (0.30, 0.06, 0.26), gold, bevel=0.02)
    box("buckle_i", (0, -D / 2 - 0.05, -0.06), (0.16, 0.06, 0.12), M("belt", "#241a1a", rough=0.3), bevel=0.01)
    # gift pattern: small white diamond studs
    for i, x in enumerate([-0.42, 0.42]):
        sphere("stud%d" % i, (x, -D / 2 - 0.015, 0.22), 0.07, white)
    bowl_hat("hat", (0.10, 0, H / 2 + 0.10), 0.52, 0.95, red, white)


def b_wooden():
    """Wooden crate: corner posts, rails, horizontal slats with gaps, diagonal braces, nails."""
    S = 1.5
    post = 0.17
    wood_a = M("wood", "#b57038", rough=0.42)
    wood_b = M("wood2", "#9a5828", rough=0.45)
    wood_c = M("wood3", "#cf9257", rough=0.38)
    nail = M("nail", "#8e99a6", rough=0.3, metal=0.7)
    hp = S / 2.0
    # bottom deck
    box("floor", (0, 0, -hp + 0.08), (S - 0.04, S - 0.04, 0.14), wood_b, bevel=0.02)
    # corner posts
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("post_%d%d" % (sx, sy), (sx * (hp - post / 2), sy * (hp - post / 2), 0.01),
                (post, post, S - 0.02), wood_b, bevel=0.025)
    # horizontal slats on 4 sides + top lid slats
    slat_h = 0.30
    gap = 0.085
    inner = S - 2 * post
    for k, z in enumerate([-hp + slat_h / 2 + 0.16, -hp + slat_h / 2 + 0.16 + slat_h + gap, -hp + slat_h / 2 + 0.16 + 2 * (slat_h + gap)]):
        mat = wood_a if k != 1 else wood_c
        for sy in (-1, 1):
            box("slat_x_%d_%d" % (k, sy), (0, sy * (hp - 0.035), z), (inner, 0.07, slat_h), mat, bevel=0.015)
            # nails at both ends
            for sx in (-1, 1):
                sphere("nail_x_%d_%d_%d" % (k, sy, sx), (sx * (inner / 2 - 0.09), sy * (hp + 0.005), z), 0.03, nail)
        for sx in (-1, 1):
            box("slat_y_%d_%d" % (k, sx), (sx * (hp - 0.035), 0, z), (0.07, inner, slat_h), mat, bevel=0.015)
            for sy in (-1, 1):
                sphere("nail_y_%d_%d_%d" % (k, sx, sy), (sx * (hp + 0.005), sy * (inner / 2 - 0.09), z), 0.03, nail)
    # diagonal braces front/back
    box("brace_f", (0, -(hp + 0.005), -0.05), (inner * 1.05, 0.05, 0.15), wood_b, bevel=0.01, rot=(0, math.radians(38), 0))
    box("brace_b", (0, hp + 0.005, -0.05), (inner * 1.05, 0.05, 0.15), wood_b, bevel=0.01, rot=(0, math.radians(-38), 0))
    # top lid slats (4 planks across X)
    for i in range(4):
        x = -inner / 2 + inner / 8.0 + i * inner / 4.0
        box("lid_%d" % i, (x, 0, hp - 0.03), (inner / 4.0 - 0.035, S - 0.04, 0.08), wood_a if i % 2 else wood_c, bevel=0.015)


def b_weapon_box():
    """Long rectangular metal weapon case: ribs, corner caps, carry handle, latches, hazard stripe."""
    L, H, D = 2.0, 0.68, 0.86
    metal = M("metal", "#465f4c", rough=0.32, metal=0.55)
    dark = M("dark", "#2b3a30", rough=0.35, metal=0.5)
    steel = M("steel", "#cfd6dc", rough=0.25, metal=0.85)
    yellow = M("hazard", "#ffd23f", rough=0.3)
    # main body + lid seam
    box("body", (0, 0, 0), (L, D, H), metal, bevel=0.06)
    box("seam", (0, 0, 0.08), (L + 0.02, D + 0.02, 0.05), dark, bevel=0.01)
    # corner caps
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                box("cap_%d%d%d" % (sx, sy, sz), (sx * (L / 2 - 0.11), sy * (D / 2 - 0.05), sz * (H / 2 - 0.09)),
                    (0.26, 0.12, 0.2), dark, bevel=0.035)
    # top ribs
    for i, x in enumerate([-0.55, 0.0, 0.55]):
        box("rib_%d" % i, (x, 0, H / 2 + 0.045), (0.16, D - 0.24, 0.09), dark, bevel=0.025)
    # carry handle
    for sx in (-1, 1):
        box("hp_%d" % sx, (sx * 0.24, 0, H / 2 + 0.16), (0.09, 0.14, 0.24), dark, bevel=0.03)
    box("handle", (0, 0, H / 2 + 0.27), (0.62, 0.13, 0.10), steel, bevel=0.04)
    # latches front
    for i, x in enumerate([-0.55, 0.55]):
        box("latch_%d" % i, (x, -D / 2 - 0.045, 0.1), (0.24, 0.09, 0.22), steel, bevel=0.03)
        box("latch_slot_%d" % i, (x, -D / 2 - 0.095, 0.1), (0.11, 0.03, 0.08), dark, bevel=0.01)
    # hazard stripe on front left
    for i in range(3):
        box("haz_%d" % i, (-0.72 + i * 0.11, -D / 2 - 0.03, 0.1), (0.075, 0.02, 0.2), yellow, bevel=0.006,
            rot=(0, math.radians(-28), 0))
    # side vent slots
    for sy in (-1, 1):
        for i in range(3):
            box("vent_%d_%d" % (sy, i), (sy * (L / 2 - 0.52), 0.0, -0.05 + i * 0.11), (0.34, 0.04, 0.045), dark, bevel=0.01)


def b_medic():
    """Medic kit: white box, coral-red cross, top handle, latches."""
    W, D, H = 1.45, 1.05, 0.95
    white = M("white", "#fff7f2", rough=0.2)
    red = M("red", "#ff3b5c", rough=0.18)
    grey = M("grey", "#b9c6d6", rough=0.28, metal=0.35)
    pink = M("pink", "#ffd1da", rough=0.25)
    box("body", (0, 0, -0.03), (W, D, H - 0.16), white, bevel=0.09)
    box("lid", (0, 0, H / 2 - 0.08), (W + 0.08, D + 0.08, 0.2), white, bevel=0.07)
    box("stripe", (0, 0, -H / 2 + 0.12), (W + 0.03, D + 0.03, 0.14), pink, bevel=0.02)
    cross_emblem("cross_front", (0, -D / 2 - 0.03, 0.03), 0.5, 0.17, 0.07, red)
    cross_emblem("cross_top", (0, 0, H / 2 + 0.035), 0.46, 0.16, 0.06, red)
    box("top_handle", (0, 0, H / 2 + 0.22), (0.52, 0.1, 0.09), red, bevel=0.04)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.22, 0, H / 2 + 0.13), (0.08, 0.1, 0.18), red, bevel=0.03)
        box("latch_%d" % sx, (sx * 0.42, -D / 2 - 0.045, 0.26), (0.17, 0.08, 0.24), grey, bevel=0.03)
    # corner bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("bump_%d%d" % (sx, sy), (sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), -H / 2 + 0.09), (0.14, 0.14, 0.14), grey, bevel=0.04)


def b_ammo():
    """Military ammo can: olive box, lid, folding handle, latches, bullet decorations."""
    W, D, H = 1.5, 1.0, 0.95
    olive = M("olive", "#5d6b3f", rough=0.34, metal=0.45)
    dark = M("dark", "#3a4429", rough=0.4, metal=0.4)
    steel = M("steel", "#c8cdd2", rough=0.25, metal=0.85)
    gold = M("gold", "#f2b632", rough=0.2, metal=0.85)
    copper = M("copper", "#c96a3a", rough=0.22, metal=0.8)
    box("body", (0, 0, -0.05), (W, D, H - 0.2), olive, bevel=0.055)
    box("lid", (0, 0, H / 2 - 0.1), (W + 0.07, D + 0.07, 0.2), olive, bevel=0.05)
    box("lid_rim", (0, 0, H / 2 - 0.21), (W + 0.1, D + 0.1, 0.05), dark, bevel=0.015)
    box("handle", (0, -D / 2 - 0.1, 0.12), (0.62, 0.08, 0.11), steel, bevel=0.035)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.22, -D / 2 - 0.05, 0.12), (0.07, 0.1, 0.14), dark, bevel=0.02)
        box("latch_%d" % sx, (sx * 0.45, -D / 2 - 0.04, 0.22), (0.16, 0.08, 0.2), steel, bevel=0.025)
    box("stencil", (0.0, -D / 2 - 0.02, -0.16), (0.85, 0.02, 0.1), M("stencil", "#e8d9a8", rough=0.5), bevel=0.006)
    # row of cartridges on top
    for i in range(3):
        x = -0.42 + i * 0.2
        cyl("cart_%d" % i, (x, 0.0, H / 2 + 0.12), 0.085, 0.28, gold, verts=16, bevel=0.01)
        cone("tip_%d" % i, (x, 0.0, H / 2 + 0.35), 0.085, 0.005, 0.2, copper, verts=16, bevel=0.008)


def b_toolbox():
    """Red metal toolbox: top handle, latches, lid seam."""
    W, D, H = 1.8, 0.95, 0.82
    red = M("red", "#e8262e", rough=0.25, metal=0.35)
    dark = M("dark", "#3b3030", rough=0.3)
    steel = M("steel", "#d5dbe0", rough=0.22, metal=0.85)
    box("body", (0, 0, -0.06), (W, D, H - 0.2), red, bevel=0.055)
    box("lid", (0, 0, H / 2 - 0.1), (W + 0.04, D + 0.04, 0.2), red, bevel=0.05)
    box("seam", (0, 0, H / 2 - 0.2), (W + 0.05, D + 0.05, 0.04), dark, bevel=0.01)
    box("handle", (0, 0, H / 2 + 0.18), (0.72, 0.1, 0.1), dark, bevel=0.04)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.3, 0, H / 2 + 0.09), (0.09, 0.11, 0.2), dark, bevel=0.03)
        box("latch_%d" % sx, (sx * 0.52, -D / 2 - 0.035, 0.13), (0.2, 0.08, 0.24), steel, bevel=0.03)
        box("bump_%d" % sx, (sx * (W / 2 - 0.05), -D / 2 - 0.03, -H / 2 + 0.1), (0.2, 0.08, 0.16), steel, bevel=0.03)


def b_safe():
    """Steel safe: inset door, dial, handle spokes, hinges."""
    W, D, H = 1.5, 1.4, 1.55
    body = M("body", "#5b7fa6", rough=0.3, metal=0.55)
    door = M("door", "#4a6b90", rough=0.3, metal=0.55)
    steel = M("steel", "#dfe6ee", rough=0.2, metal=0.9)
    dark = M("dark", "#2e3a4a", rough=0.35, metal=0.5)
    box("body", (0, 0, 0), (W, D, H), body, bevel=0.08)
    box("door", (0.0, -D / 2 - 0.02, 0.0), (W - 0.3, 0.1, H - 0.3), door, bevel=0.05)
    box("door_plate", (0.0, -D / 2 - 0.065, 0.0), (0.62, 0.04, 0.62), dark, bevel=0.04)
    disc_face("dial", (-0.0, -D / 2 - 0.11, 0.05), 0.2, 0.08, steel)
    disc_face("dial_knob", (0.0, -D / 2 - 0.17, 0.05), 0.075, 0.07, dark)
    # dial ticks
    for i in range(8):
        a = i * TAU_8
        sphere("tick_%d" % i, (math.cos(a) * 0.27, -D / 2 - 0.085, 0.05 + math.sin(a) * 0.27), 0.025, steel)
    # handle bar + spokes
    box("handle_bar", (0.48, -D / 2 - 0.11, 0.0), (0.09, 0.08, 0.62), steel, bevel=0.03)
    for sz in (-1, 1):
        box("spoke_%d" % sz, (0.48, -D / 2 - 0.07, sz * 0.26), (0.14, 0.08, 0.1), steel, bevel=0.02)
    # hinges
    for sz in (-1, 1):
        cyl("hinge_%d" % sz, (-(W / 2 - 0.11), -D / 2 - 0.03, sz * 0.42), 0.075, 0.34, dark, verts=16)
    for sx in (-1, 1):
        for sy in (-1, 1):
            sphere("foot_%d%d" % (sx, sy), (sx * (W / 2 - 0.16), sy * (D / 2 - 0.16), -H / 2), 0.1, dark)


def b_treasure():
    """Treasure chest: wooden body, rounded lid, gold bands, lock."""
    W, D, H = 1.75, 1.05, 0.82
    wood = M("wood", "#a1612c", rough=0.4)
    wood_d = M("wood_d", "#7c4620", rough=0.45)
    gold = M("gold", "#ffcf3d", rough=0.18, metal=0.85)
    dark = M("dark", "#4a2a14", rough=0.45)
    box("body", (0, 0, -0.36), (W, D, H), wood, bevel=0.055)
    box("base", (0, 0, -0.75), (W + 0.06, D + 0.06, 0.12), wood_d, bevel=0.04)
    # rounded lid: big cylinder along X squashed + top box
    cyl("lid_top", (0, 0, 0.06), D * 0.5, W - 0.02, wood, rot=(0, PI / 2, 0), verts=28, bevel=0.02).scale = (1.0, 1.0, 0.78)
    box("lid_band", (0, 0, 0.08), (W + 0.02, D + 0.02, 0.09), dark, bevel=0.02)
    # gold bands
    for x in (-0.56, 0.0, 0.56):
        box("band_%d" % int(x * 100), (x, 0, -0.32), (0.14, D + 0.06, H + 0.04), gold, bevel=0.025)
        box("band_top_%d" % int(x * 100), (x, 0, 0.44), (0.14, D * 0.62, 0.14), gold, bevel=0.03)
    box("lock_plate", (0, -D / 2 - 0.07, -0.12), (0.34, 0.08, 0.38), gold, bevel=0.045)
    box("lock_hole", (0, -D / 2 - 0.12, -0.16), (0.09, 0.04, 0.14), dark, bevel=0.015)
    sphere("lock_ring", (0, -D / 2 - 0.115, 0.02), 0.055, dark)


def b_cardboard():
    """Cardboard moving box: tape, seams, shipping label."""
    W, D, H = 1.55, 1.3, 1.2
    card = M("card", "#d9a56b", rough=0.55)
    card_d = M("card_d", "#bf8b52", rough=0.55)
    tape = M("tape", "#f2e2c4", rough=0.3)
    white = M("label", "#fffaf2", rough=0.4)
    red = M("red", "#ff4d5e", rough=0.4)
    ink = M("ink", "#5b4632", rough=0.5)
    box("body", (0, 0, 0), (W, D, H), card, bevel=0.04)
    box("tape_top", (0, 0, H / 2 + 0.012), (W + 0.03, 0.27, 0.03), tape, bevel=0.008)
    box("tape_front", (0, -D / 2 - 0.012, H / 2 - 0.17), (0.27, 0.03, 0.36), tape, bevel=0.008)
    box("tape_back", (0, D / 2 + 0.012, H / 2 - 0.17), (0.27, 0.03, 0.36), tape, bevel=0.008)
    box("seam", (0, 0, H / 2 + 0.006), (W - 0.08, 0.02, 0.02), card_d, bevel=0.004)
    # shipping label
    box("label", (-0.28, -D / 2 - 0.018, 0.02), (0.52, 0.025, 0.36), white, bevel=0.012)
    for i, w in enumerate([0.34, 0.28, 0.36]):
        box("line_%d" % i, (-0.28, -D / 2 - 0.034, 0.11 - i * 0.07), (w, 0.02, 0.03), ink, bevel=0.004)
    box("fragile", (-0.28, -D / 2 - 0.034, -0.1), (0.34, 0.02, 0.055), red, bevel=0.006)
    # barcode
    for i in range(7):
        box("bar_%d" % i, (0.38 + i * 0.035, -D / 2 - 0.02, 0.07 + (0.03 if i % 2 else 0.0)), (0.014, 0.02, 0.2 if i % 2 else 0.16), ink, bevel=0.002)
    # corner marker
    box("corner_mark", (W / 2 - 0.2, -D / 2 - 0.02, -H / 2 + 0.2), (0.2, 0.03, 0.12), card_d, bevel=0.01)


def b_milk_crate():
    """Plastic milk crate: open frame with rails & posts (holes between)."""
    S = 1.45
    plastic = M("plastic", "#22c0f5", rough=0.2)
    dark = M("dark", "#0f8fc4", rough=0.25)
    hp = S / 2
    box("base", (0, 0, -hp + 0.09), (S - 0.06, S - 0.06, 0.15), dark, bevel=0.03)
    # corner posts
    post = 0.16
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("post_%d%d" % (sx, sy), (sx * (hp - post / 2), sy * (hp - post / 2), 0.0), (post, post, S), plastic, bevel=0.03)
    # horizontal rails (top, middle, lower)
    for k, z in enumerate([hp - 0.09, 0.05, -0.42]):
        bar_w = 0.16 if k == 0 else 0.11
        for sy in (-1, 1):
            box("rail_x_%d_%d" % (k, sy), (0, sy * (hp - 0.07), z), (S - 0.06, 0.13, bar_w), plastic, bevel=0.025)
        for sx in (-1, 1):
            box("rail_y_%d_%d" % (k, sx), (sx * (hp - 0.07), 0, z), (0.13, S - 0.06, bar_w), plastic, bevel=0.025)
    # vertical divider ribs per side (two per side)
    for i in (-1, 1):
        x = i * 0.28
        for sy in (-1, 1):
            box("vrib_x_%d_%d" % (i, sy), (x, sy * (hp - 0.07), -0.19), (0.1, 0.12, 0.4), plastic, bevel=0.02)
            box("vrib_x2_%d_%d" % (i, sy), (x, sy * (hp - 0.07), 0.34), (0.1, 0.12, 0.34), plastic, bevel=0.02)
        for sx in (-1, 1):
            box("vrib_y_%d_%d" % (i, sx), (sx * (hp - 0.07), x, -0.19), (0.12, 0.1, 0.4), plastic, bevel=0.02)
            box("vrib_y2_%d_%d" % (i, sx), (sx * (hp - 0.07), x, 0.34), (0.12, 0.1, 0.34), plastic, bevel=0.02)


def b_icebox():
    """Cooler / icebox: ice-blue body, blue lid, carry handle, snowflake emblem."""
    W, D, H = 1.5, 1.1, 0.86
    body = M("body", "#c6f2ff", rough=0.2)
    lid = M("lid", "#2fa8e8", rough=0.2)
    white = M("white", "#ffffff", rough=0.18)
    grey = M("grey", "#9fb3c8", rough=0.28, metal=0.3)
    box("body", (0, 0, -0.12), (W, D, H), body, bevel=0.09)
    box("lid", (0, 0, H / 2 + 0.06), (W + 0.1, D + 0.1, 0.28), lid, bevel=0.09)
    box("lid_rim", (0, 0, H / 2 - 0.12), (W + 0.06, D + 0.06, 0.08), white, bevel=0.03)
    box("handle", (0, 0, H / 2 + 0.36), (0.6, 0.1, 0.1), white, bevel=0.045)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.26, 0, H / 2 + 0.25), (0.08, 0.1, 0.2), white, bevel=0.03)
        box("latch_%d" % sx, (sx * 0.48, -D / 2 - 0.045, 0.14), (0.16, 0.08, 0.22), grey, bevel=0.03)
    # snowflake on front (disc + 3 crossed bars)
    disc_face("snow_bg", (-0.0, -D / 2 - 0.015, -0.12), 0.27, 0.04, lid)
    for i in range(3):
        box("snow_%d" % i, (-0.0, -D / 2 - 0.05, -0.12), (0.06, 0.03, 0.36), white, bevel=0.01, rot=(0, i * PI / 3.0, 0))


def b_pizza_box():
    """Flat square pizza box: lid seam, logo, pepperoni, green stripe."""
    W, H = 1.95, 0.22
    card = M("card", "#e9c48b", rough=0.5)
    card_d = M("card_d", "#cfa363", rough=0.5)
    red = M("red", "#e8342e", rough=0.35)
    cream = M("cream", "#fff3d2", rough=0.4)
    green = M("green", "#3fae5c", rough=0.35)
    box("body", (0, 0, 0), (W, W, H), card, bevel=0.035)
    box("lid", (0, 0, H / 2 + 0.01), (W + 0.02, W + 0.02, H * 0.45), card, bevel=0.035)
    box("seam", (0, 0, H / 2 + 0.035), (W - 0.06, W - 0.06, 0.02), card_d, bevel=0.006)
    # logo disc on top
    disc_face("logo", (0.0, -0.0, H / 2 + 0.06), 0.52, 0.05, red, rot=(0, 0, 0))
    disc_face("logo_in", (0.0, 0.0, H / 2 + 0.09), 0.4, 0.04, cream, rot=(0, 0, 0))
    for (px, py) in [(-0.17, -0.14), (0.16, -0.12), (0.02, 0.17), (0.19, 0.12), (-0.16, 0.15)]:
        disc_face("pep_%.2f_%.2f" % (px, py), (px, py, H / 2 + 0.12), 0.075, 0.03, red, rot=(0, 0, 0))
    box("green_stripe", (0, -W / 2 - 0.005, 0.0), (W * 0.98, 0.02, 0.07), green, bevel=0.008)
    box("tab", (-0.82, -W / 2 - 0.01, 0.05), (0.24, 0.02, 0.16), card_d, bevel=0.02)


def b_gold():
    """Gold treasure crate: shiny gold cube, corner studs, crown on top."""
    S = 1.5
    gold = M("gold", "#ffcc33", rough=0.16, metal=0.95)
    gold_d = M("gold_d", "#e8a91f", rough=0.2, metal=0.9)
    red = M("red", "#ff3b5c", rough=0.15)
    blue = M("blue", "#3aa8ff", rough=0.15)
    box("body", (0, 0, 0), (S, S, S), gold, bevel=0.1)
    box("inset", (0, 0, 0), (S - 0.34, S + 0.03, S - 0.34), gold_d, bevel=0.08)
    hp = S / 2
    # corner + edge studs
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                sphere("stud_%d%d%d" % (sx, sy, sz), (sx * (hp - 0.07), sy * (hp - 0.07), sz * (hp - 0.07)), 0.085, gold, segs=14, rings=8)
    for i, z in enumerate([-0.42, 0.0, 0.42]):
        for sy in (-1, 1):
            sphere("mid_x_%d_%d" % (i, sy), (0.0, sy * (hp - 0.02), z), 0.06, gold, segs=12, rings=8)
        for sx in (-1, 1):
            sphere("mid_y_%d_%d" % (i, sx), (sx * (hp - 0.02), 0.0, z), 0.06, gold, segs=12, rings=8)
    # crown on top
    cyl("crown_base", (0, 0, hp + 0.07), 0.46, 0.14, gold_d, verts=20, bevel=0.02)
    for i in range(5):
        a = i * PI * 2.0 / 5.0
        cx, cy = math.cos(a) * 0.36, math.sin(a) * 0.36
        cone("crown_spike_%d" % i, (cx, cy, hp + 0.3), 0.11, 0.01, 0.32, gold, verts=8, bevel=0.01)
        sphere("crown_gem_%d" % i, (math.cos(a) * 0.36, math.sin(a) * 0.36, hp + 0.48), 0.05, red if i % 2 else blue, segs=10, rings=6)
    # front gem
    sphere("front_gem", (0, -hp - 0.02, 0), 0.22, red, scale=(1, 0.5, 1.25), segs=16, rings=10)


def b_neon():
    """Futuristic neon crate: dark body, glowing edge strips, corner cubes."""
    S = 1.4
    dark = M("dark", "#1b1f4d", rough=0.28, metal=0.3)
    chrome = M("chrome", "#9aa7ff", rough=0.18, metal=0.8)
    cyan = M("cyan", "#4ff6ff", rough=0.2, emis=3.5)
    magenta = M("magenta", "#ff4fd8", rough=0.2, emis=3.5)
    box("body", (0, 0, 0), (S, S, S), dark, bevel=0.08)
    hp = S / 2 + 0.01
    ew = 0.075
    # 12 glowing edges alternating cyan/magenta
    mats = [cyan, magenta]
    idx = 0
    for sy in (-1, 1):
        for sz in (-1, 1):
            box("ex_%d%d" % (sy, sz), (0, sy * hp, sz * hp), (S + 0.05, ew, ew), mats[idx % 2], bevel=0.02)
            idx += 1
    for sx in (-1, 1):
        for sz in (-1, 1):
            box("ey_%d%d" % (sx, sz), (sx * hp, 0, sz * hp), (ew, S + 0.05, ew), mats[idx % 2], bevel=0.02)
            idx += 1
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("ez_%d%d" % (sx, sy), (sx * hp, sy * hp, 0), (ew, ew, S + 0.05), mats[idx % 2], bevel=0.02)
            idx += 1
    # corner cubes
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                box("corner_%d%d%d" % (sx, sy, sz), (sx * (S / 2 - 0.04), sy * (S / 2 - 0.04), sz * (S / 2 - 0.04)), (0.2, 0.2, 0.2), chrome, bevel=0.04)
    # center glowing panels on front/back
    box("panel_f", (0, -S / 2 - 0.025, 0), (0.62, 0.03, 0.62), magenta, bevel=0.02)
    box("panel_f_in", (0, -S / 2 - 0.045, 0), (0.36, 0.03, 0.36), dark, bevel=0.02)
    box("panel_b", (0, S / 2 + 0.025, 0), (0.62, 0.03, 0.62), cyan, bevel=0.02)


def b_toy_box():
    """Toy chest: yellow box, blue lid, big star, corner balls, handle."""
    W, D, H = 1.6, 1.1, 1.0
    yellow = M("yellow", "#ffd93d", rough=0.2)
    blue = M("blue", "#4fd9ff", rough=0.2)
    red = M("red", "#ff6b6b", rough=0.2)
    green = M("green", "#5fe08a", rough=0.2)
    white = M("white", "#ffffff", rough=0.2)
    box("body", (0, 0, -0.08), (W, D, H - 0.16), yellow, bevel=0.09)
    box("lid", (0, 0, H / 2 - 0.04), (W + 0.1, D + 0.1, 0.28), blue, bevel=0.1)
    box("lid_trim", (0, 0, H / 2 - 0.19), (W + 0.12, D + 0.12, 0.07), white, bevel=0.03)
    star("star_front", (0, -D / 2 - 0.04, -0.08), 0.32, 0.14, 0.08, red)
    for sx in (-1, 1):
        for sy in (-1, 1):
            sphere("ball_%d%d" % (sx, sy), (sx * (W / 2 - 0.07), sy * (D / 2 - 0.07), -H / 2 + 0.1), 0.12, green if (sx + sy) > 0 else red, segs=14, rings=8)
    box("handle", (0, 0, H / 2 + 0.18), (0.56, 0.1, 0.1), white, bevel=0.04)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.24, 0, H / 2 + 0.08), (0.08, 0.1, 0.18), white, bevel=0.03)


def b_parcel():
    """Parcel: brown box, twine cross, stamps and stickers."""
    W, D, H = 1.4, 1.2, 1.1
    card = M("card", "#c98f5a", rough=0.5)
    card_d = M("card_d", "#ad7646", rough=0.5)
    twine = M("twine", "#f5ead0", rough=0.4)
    white = M("white", "#fffaf2", rough=0.4)
    red = M("red", "#ff4d5e", rough=0.4)
    blue = M("blue", "#3a6ff0", rough=0.4)
    orange = M("orange", "#ff9a1f", rough=0.4)
    box("body", (0, 0, 0), (W, D, H), card, bevel=0.04)
    box("flap", (0, 0, H / 2 + 0.01), (W - 0.1, D - 0.1, 0.03), card_d, bevel=0.01)
    # twine cross
    box("twine_top_x", (0, 0, H / 2 + 0.03), (W + 0.02, 0.07, 0.03), twine, bevel=0.01)
    box("twine_top_y", (0, 0, H / 2 + 0.03), (0.07, D + 0.02, 0.03), twine, bevel=0.01)
    box("twine_f", (0, -D / 2 - 0.02, 0), (0.07, 0.03, H + 0.02), twine, bevel=0.01)
    box("twine_b", (0, D / 2 + 0.02, 0), (0.07, 0.03, H + 0.02), twine, bevel=0.01)
    box("twine_l", (-W / 2 - 0.02, 0, 0), (0.03, 0.07, H + 0.02), twine, bevel=0.01)
    box("twine_r", (W / 2 + 0.02, 0, 0), (0.03, 0.07, H + 0.02), twine, bevel=0.01)
    # stamp / label
    box("label", (-0.3, -D / 2 - 0.018, 0.12), (0.44, 0.03, 0.3), white, bevel=0.012)
    box("stamp", (0.36, -D / 2 - 0.02, 0.2), (0.24, 0.025, 0.2), blue, bevel=0.012)
    box("stamp_in", (0.36, -D / 2 - 0.035, 0.2), (0.16, 0.02, 0.12), white, bevel=0.008)
    disc_face("sticker", (-0.34, -D / 2 - 0.03, -0.22), 0.12, 0.03, orange)
    disc_face("sticker2", (0.36, -D / 2 - 0.03, -0.22), 0.11, 0.03, red)


def b_military():
    """Army supply crate: olive slats, corner brackets, white star, rope handles."""
    S = 1.55
    post = 0.17
    olive_a = M("olive_a", "#6b7a45", rough=0.45)
    olive_b = M("olive_b", "#56653a", rough=0.48)
    olive_c = M("olive_c", "#7d8c54", rough=0.42)
    white = M("white", "#f2efdc", rough=0.45)
    steel = M("steel", "#8d969c", rough=0.35, metal=0.6)
    rope = M("rope", "#c9a46a", rough=0.6)
    hp = S / 2
    box("floor", (0, 0, -hp + 0.08), (S - 0.04, S - 0.04, 0.14), olive_b, bevel=0.02)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("post_%d%d" % (sx, sy), (sx * (hp - post / 2), sy * (hp - post / 2), 0), (post, post, S - 0.02), olive_b, bevel=0.025)
            box("bracket_%d%d" % (sx, sy), (sx * (hp - 0.02), sy * (hp - 0.02), -hp + 0.1), (0.22, 0.22, 0.2), steel, bevel=0.03)
    inner = S - 2 * post
    slat_h = 0.31
    gap = 0.08
    for k, z in enumerate([-hp + slat_h / 2 + 0.15, -hp + slat_h / 2 + 0.15 + slat_h + gap, -hp + slat_h / 2 + 0.15 + 2 * (slat_h + gap)]):
        mat = olive_a if k != 1 else olive_c
        for sy in (-1, 1):
            box("slat_x_%d_%d" % (k, sy), (0, sy * (hp - 0.035), z), (inner, 0.07, slat_h), mat, bevel=0.015)
        for sx in (-1, 1):
            box("slat_y_%d_%d" % (k, sx), (sx * (hp - 0.035), 0, z), (0.07, inner, slat_h), mat, bevel=0.015)
    # rope handles on left/right sides
    for sx in (-1, 1):
        torus("rope_%d" % sx, (sx * (hp + 0.06), 0, 0.1), 0.17, 0.045, rope, rot=(0, PI / 2, 0))
    # star stencil front & top lid
    star("star_front", (0, -(hp + 0.055), 0.06), 0.34, 0.15, 0.05, white)
    for i in range(3):
        x = -inner / 2 + inner / 6.0 + i * inner / 3.0
        box("lid_%d" % i, (x, 0, hp - 0.035), (inner / 3.0 - 0.04, S - 0.04, 0.08), olive_a if i % 2 else olive_c, bevel=0.015)


def b_candy():
    """Candy box: cream box with pink stripes, lollipop on top, sprinkles."""
    W, D, H = 1.42, 1.12, 1.0
    cream = M("cream", "#fff0f6", rough=0.18)
    pink = M("pink", "#ff5fa8", rough=0.18)
    mint = M("mint", "#7ff0d0", rough=0.18)
    white = M("white", "#ffffff", rough=0.16)
    yellow = M("yellow", "#ffd93d", rough=0.18)
    box("body", (0, 0, -0.03), (W, D, H - 0.14), cream, bevel=0.1)
    box("lid", (0, 0, H / 2 - 0.03), (W + 0.1, D + 0.1, 0.26), cream, bevel=0.11)
    # pink stripes on front/back/top
    for i in range(4):
        x = -0.48 + i * 0.32
        box("stripe_f_%d" % i, (x, -D / 2 - 0.02, -0.06), (0.13, 0.03, H - 0.2), pink, bevel=0.012)
        box("stripe_b_%d" % i, (x, D / 2 + 0.02, -0.06), (0.13, 0.03, H - 0.2), pink, bevel=0.012)
        box("stripe_t_%d" % i, (x, 0, H / 2 + 0.105), (0.13, D + 0.02, 0.03), pink, bevel=0.012)
    # lollipop on top: white stick, swirl disc
    cyl("stick", (0.3, 0.05, H / 2 + 0.35), 0.045, 0.62, white, verts=12, bevel=0.008)
    disc_face("pop", (0.3, -0.05, H / 2 + 0.68), 0.42, 0.12, pink, rot=(PI / 2, 0, 0))
    torus("pop_swirl", (0.3, -0.125, H / 2 + 0.68), 0.26, 0.045, white, rot=(PI / 2, 0, 0))
    disc_face("pop_center", (0.3, -0.13, H / 2 + 0.68), 0.08, 0.06, white, rot=(PI / 2, 0, 0))
    # sprinkles on front
    sprinkles = [(-0.28, 0.2, yellow), (0.02, -0.25, mint), (0.34, 0.12, yellow), (-0.1, 0.32, mint), (0.28, -0.28, pink)]
    for i, (sx, sz, mat) in enumerate(sprinkles):
        box("spr_%d" % i, (sx, -D / 2 - 0.03, sz), (0.14, 0.035, 0.05), mat, bevel=0.012, rot=(0, 0.5 + i, 0))


def b_tnt():
    """TNT crate: red dynamite box, hazard stripes, dynamite sticks with fuses."""
    W, D, H = 1.55, 1.05, 0.9
    red = M("red", "#c8322b", rough=0.35)
    dark = M("dark", "#3a2420", rough=0.4)
    yellow = M("yellow", "#ffd23f", rough=0.3)
    stick = M("stick", "#e6392f", rough=0.3)
    band = M("band", "#ffe066", rough=0.3)
    fuse = M("fuse", "#4a3a2a", rough=0.6)
    box("body", (0, 0, -0.05), (W, D, H - 0.16), red, bevel=0.055)
    box("lid", (0, 0, H / 2 - 0.09), (W + 0.05, D + 0.05, 0.18), red, bevel=0.045)
    box("lid_dark", (0, 0, H / 2 - 0.2), (W + 0.07, D + 0.07, 0.05), dark, bevel=0.015)
    # hazard stripe front with yellow + black diagonal bars
    box("haz_bg", (0, -D / 2 - 0.03, -0.02), (W * 0.9, 0.03, 0.24), dark, bevel=0.015)
    for i in range(8):
        box("haz_%d" % i, (-0.62 + i * 0.18, -D / 2 - 0.045, -0.02), (0.09, 0.02, 0.2), yellow, bevel=0.006,
            rot=(0, math.radians(-30), 0))
    # dynamite sticks standing on top
    for i in range(3):
        x = -0.34 + i * 0.34
        cyl("dyn_%d" % i, (x, 0.0, H / 2 + 0.3), 0.13, 0.78, stick, verts=18, bevel=0.015)
        cyl("dyn_band_%d" % i, (x, 0.0, H / 2 + 0.16), 0.14, 0.09, band, verts=18, bevel=0.01)
        cyl("dyn_top_%d" % i, (x, 0.0, H / 2 + 0.67), 0.11, 0.04, dark, verts=18, bevel=0.008)
        cyl("dyn_fuse_%d" % i, (x, 0.0, H / 2 + 0.8), 0.03, 0.2, fuse, rot=(0.3 * (i - 1), 0.25, 0), verts=8, bevel=0.005)
    # corner caps
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("cap_%d%d" % (sx, sy), (sx * (W / 2 - 0.04), sy * (D / 2 - 0.04), -H / 2 + 0.08), (0.14, 0.14, 0.14), dark, bevel=0.035)


def b_briefcase():
    """Leather briefcase: flat brown case, gold latches, handle, straps, sticker."""
    W, D, H = 1.7, 1.15, 0.42
    leather = M("leather", "#8a5a33", rough=0.42)
    leather_d = M("leather_d", "#6d4526", rough=0.45)
    gold = M("gold", "#ffd24a", rough=0.2, metal=0.75)
    teal = M("teal", "#4fd9ff", rough=0.3)
    box("body", (0, 0, 0), (W, H, D), leather, bevel=0.1)
    box("seam", (0, 0, 0.0), (W + 0.015, H + 0.015, 0.05), leather_d, bevel=0.015)
    # straps
    for sx in (-1, 1):
        box("strap_%d" % sx, (sx * 0.5, 0, 0), (0.11, H + 0.05, D + 0.05), leather_d, bevel=0.02)
    # handle
    box("handle", (0, 0, D / 2 + 0.2), (0.56, 0.1, 0.1), leather_d, bevel=0.04)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.22, 0, D / 2 + 0.1), (0.08, 0.1, 0.2), leather_d, bevel=0.03)
        box("latch_%d" % sx, (sx * 0.3, -H / 2 - 0.035, 0.02), (0.18, 0.07, 16.0 * 0.0 + 0.2), gold, bevel=0.03)
    # sticker
    box("sticker", (-0.68, -H / 2 - 0.02, 0.1), (0.24, 0.03, 0.18), teal, bevel=0.015, rot=(0, 0, 0))
    box("sticker_stripe", (-0.68, -H / 2 - 0.038, 0.1), (0.18, 0.02, 0.05), gold, bevel=0.01)


def b_lockbox():
    """Cash lockbox: steel box with slot, top handle, latch, hinges, feet."""
    W, D, H = 1.6, 1.1, 0.62
    steel = M("steel", "#6f7d95", rough=0.3, metal=0.5)
    steel_d = M("steel_d", "#55617a", rough=0.32, metal=0.5)
    chrome = M("chrome", "#dfe6ee", rough=0.2, metal=0.9)
    yellow = M("yellow", "#ffd23f", rough=0.25, metal=0.3)
    black = M("black", "#22252c", rough=0.4)
    box("body", (0, 0, -0.05), (W, D, H * 0.72), steel, bevel=0.065)
    box("lid", (0, 0, H / 2 - 0.07), (W + 0.04, D + 0.04, 0.19), steel_d, bevel=0.055)
    box("seam", (0, 0, H / 2 - 0.17), (W + 0.05, D + 0.05, 0.035), black, bevel=0.01)
    box("slot", (0, 0, H / 2 + 0.035), (0.68, 0.13, 0.05), black, bevel=0.02)
    box("slot_rim", (0, 0, H / 2 + 0.02), (0.76, 0.21, 0.03), chrome, bevel=0.015)
    box("handle", (0, 0, H / 2 + 0.22), (0.6, 0.1, 0.09), black, bevel=0.04)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.24, 0, H / 2 + 0.13), (0.08, 0.1, 0.16), black, bevel=0.03)
        box("latch_%d" % sx, (sx * 0.45, -D / 2 - 0.035, 0.12), (0.18, 0.07, 0.22), chrome, bevel=0.03)
        cyl("hinge_%d" % sx, (sx * 0.6, D / 2 + 0.025, 0.12), 0.055, 0.24, black, rot=(PI / 2, 0, 0), verts=14)
        for sy in (-1, 1):
            sphere("foot_%d%d" % (sx, sy), (sx * (W / 2 - 0.16), sy * (D / 2 - 0.16), -H / 2 - 0.02), 0.085, black, segs=12, rings=8)
    disc_face("logo", (0, -D / 2 - 0.025, -0.06), 0.16, 0.04, yellow)


def b_lunchbox():
    """Pastel mint lunchbox: rounded body, lid lip, handle, orange clasp, star sticker."""
    W, D, H = 1.5, 1.1, 0.85
    mint = M("mint", "#7fe8c5", rough=0.2)
    mint_d = M("mint_d", "#5ecfae", rough=0.22)
    orange = M("orange", "#ff9a1f", rough=0.2)
    yellow = M("yellow", "#ffd93d", rough=0.2)
    white = M("white", "#ffffff", rough=0.18)
    box("body", (0, 0, -0.05), (W, D, H - 0.16), mint, bevel=0.13)
    box("lid", (0, 0, H / 2 - 0.07), (W + 0.08, D + 0.08, 0.24), mint_d, bevel=0.12)
    box("lip", (0, 0, H / 2 - 0.19), (W + 0.1, D + 0.1, 0.07), white, bevel=0.035)
    box("clasp", (0, -D / 2 - 0.07, 0.14), (0.26, 0.1, 0.26), orange, bevel=0.045)
    star("star_front", (-0.42, -D / 2 - 0.04, -0.12), 0.19, 0.09, 0.05, yellow)
    star("star_front2", (0.42, -D / 2 - 0.04, -0.12), 0.14, 0.065, 0.05, white)
    box("handle", (0, 0, H / 2 + 0.2), (0.58, 0.1, 0.1), mint_d, bevel=0.045)
    for sx in (-1, 1):
        box("hh_%d" % sx, (sx * 0.25, 0, H / 2 + 0.1), (0.08, 0.1, 0.18), mint_d, bevel=0.03)
        cyl("hinge_%d" % sx, (sx * 0.45, D / 2 + 0.015, 0.12), 0.05, 0.22, white, rot=(PI / 2, 0, 0), verts=12)


def b_crystal():
    """Magical crystal crate: dark purple body, gold trims, glowing cyan shards, gem."""
    W, D, H = 1.4, 1.3, 0.95
    purple = M("purple", "#5b3aa8", rough=0.28, metal=0.2)
    purple_d = M("purple_d", "#41287d", rough=0.3)
    gold = M("gold", "#ffd24a", rough=0.18, metal=0.8)
    cyan = M("cyan", "#5ff5ff", rough=0.12, emis=3.0)
    pink = M("pink", "#ff7ad9", rough=0.12, emis=2.5)
    box("body", (0, 0, 0), (W, D, H), purple, bevel=0.08)
    box("trim_top", (0, 0, H / 2 - 0.02), (W + 0.06, D + 0.06, 0.12), gold, bevel=0.03)
    box("trim_bot", (0, 0, -H / 2 + 0.02), (W + 0.06, D + 0.06, 0.12), gold, bevel=0.03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("trim_v_%d%d" % (sx, sy), (sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), 0), (0.11, 0.11, H), gold, bevel=0.03)
    # glowing crystal shards on top
    shard_specs = [
        (0.0, 0.0, 0.75, 0.24, 0.0, 0.0, cyan),
        (-0.36, 0.1, 0.55, 0.18, -0.42, 0.15, pink),
        (0.38, -0.08, 0.52, 0.17, 0.45, -0.12, cyan),
        (0.08, 0.34, 0.46, 0.15, 0.1, 0.45, cyan),
        (-0.1, -0.36, 0.44, 0.14, -0.1, -0.5, pink),
    ]
    for i, (x, y, h, r, rx, ry, mat) in enumerate(shard_specs):
        cone("shard_%d" % i, (x, y, H / 2 + h * 0.42), r, 0.01, h, mat, rot=(rx, ry, 0), verts=6, bevel=0.005)
    # front gem
    disc_face("gem_ring", (0, -D / 2 - 0.03, 0.0), 0.34, 0.06, gold)
    cone("gem", (0, -D / 2 - 0.08, 0.0), 0.24, 0.02, 0.14, purple_d, rot=(PI / 2, 0, 0), verts=6, bevel=0.01)
    # sparkles
    for i, (x, y, z) in enumerate([(-0.5, -D / 2 - 0.05, 0.28), (0.52, -D / 2 - 0.05, -0.2), (0.2, -D / 2 - 0.05, 0.34)]):
        sphere("spark_%d" % i, (x, y, z), 0.05, cyan if i % 2 else pink, segs=8, rings=6)


def b_mystery():
    """Mystery crate: purple box, gold trim, big blocky question mark, stars."""
    W, D, H = 1.5, 1.3, 1.2
    purple = M("purple", "#7b3fe4", rough=0.2)
    purple_d = M("purple_d", "#5a2bb3", rough=0.25)
    gold = M("gold", "#ffd24a", rough=0.18, metal=0.8)
    white = M("white", "#fff6d8", rough=0.18, emis=0.6)
    box("body", (0, 0, 0), (W, D, H), purple, bevel=0.09)
    box("lid", (0, 0, H / 2 - 0.02), (W + 0.08, D + 0.08, 0.26), purple_d, bevel=0.09)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                box("corner_%d%d%d" % (sx, sy, sz), (sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), sz * (H / 2 - 0.02)), (0.18, 0.18, 0.18), gold, bevel=0.04)
    # question mark front: ring + stem + dot
    fy = -D / 2 - 0.045
    torus("q_ring", (0.0, fy, 0.22), 0.27, 0.085, white, rot=(PI / 2, 0, 0))
    box("q_stem", (0.13, fy, -0.06), (0.17, 0.11, 0.3), white, bevel=0.03)
    sphere("q_dot", (0.0, fy, -0.36), 0.115, white, segs=14, rings=8)
    # small stars
    star("star_l", (-0.5, fy, 0.38), 0.13, 0.06, 0.05, gold)
    star("star_r", (0.5, fy, -0.32), 0.11, 0.05, 0.05, gold)
    # top ? ring + dot
    torus("t_ring", (0.0, 0.0, H / 2 + 0.28), 0.2, 0.06, gold, rot=(0, 0, 0))
    sphere("t_dot", (0.0, -0.22, H / 2 + 0.08), 0.08, gold, segs=12, rings=8)


TAU_8 = PI * 2.0 / 8.0

BUILDERS = [
    ("present", b_present),
    ("santa", b_santa),
    ("wooden", b_wooden),
    ("weapon_box", b_weapon_box),
    ("medic", b_medic),
    ("ammo", b_ammo),
    ("toolbox", b_toolbox),
    ("safe", b_safe),
    ("treasure", b_treasure),
    ("cardboard", b_cardboard),
    ("milk_crate", b_milk_crate),
    ("icebox", b_icebox),
    ("pizza_box", b_pizza_box),
    ("gold", b_gold),
    ("neon", b_neon),
    ("toy_box", b_toy_box),
    ("parcel", b_parcel),
    ("military", b_military),
    ("candy", b_candy),
    ("tnt", b_tnt),
    ("briefcase", b_briefcase),
    ("lockbox", b_lockbox),
    ("lunchbox", b_lunchbox),
    ("crystal", b_crystal),
    ("mystery", b_mystery),
]


def finish_model(name: str, target: float = 2.0):
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    center = (lo + hi) * 0.5
    ext = hi - lo
    s = target / max(ext.x, ext.y, ext.z)
    for o in objs:
        o.location = (o.location - center) * s
        o.scale = o.scale * s
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(38))
    except Exception as e:
        print("auto smooth failed:", e)
    dims = (ext * s)
    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_apply=True, export_yup=True)
    return {"id": name, "file": "res://assets/crates/%s.glb" % name,
            "parts": len(objs), "dims": [round(dims.x, 2), round(dims.y, 2), round(dims.z, 2)]}
    # dims in Blender order (X, depth, height)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest = []
    for i, (name, fn) in enumerate(BUILDERS):
        reset_scene()
        global _MATS
        _MATS = {}
        fn()
        info = finish_model(name)
        info["id"] = i
        info["name"] = name
        manifest.append(info)
        print("BUILT %2d %-12s parts=%2d dims=%s" % (i, name, info["parts"], info["dims"]))
    with open(os.path.join(OUT_DIR, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("DONE %d models" % len(manifest))


if __name__ == "__main__":
    main()
