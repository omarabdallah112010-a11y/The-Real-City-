# Blender 4.x background-capable asset generator.
# Run: blender --background --python tools/blender/create_alexandria_walkup.py
# Output: assets/models/alexandria_walkup_01/alexandria_walkup_01.glb
#
# Original game asset inspired by common contemporary Alexandria residential
# typologies. It is not a reconstruction of a specific address or landmark.

import bpy
import math
import os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "models", "alexandria_walkup_01")
OUT_GLB = os.path.join(OUT_DIR, "alexandria_walkup_01.glb")
COLLECTION_NAME = "Alexandria_Walkup_01"
FLOORS = 5
FLOOR_H = 3.15
WIDTH = 15.6
DEPTH = 11.4
FRONT_Y = -DEPTH * 0.5

# Palette: weathered warm plaster, limestone trim, dark aluminium, muted glass.
PALETTE = {
    "plaster_sand": (0.63, 0.54, 0.42, 1.0),
    "plaster_light": (0.76, 0.68, 0.55, 1.0),
    "plaster_warm": (0.52, 0.43, 0.34, 1.0),
    "limestone": (0.82, 0.75, 0.63, 1.0),
    "shadow_reveal": (0.16, 0.18, 0.18, 1.0),
    "glass_bluegrey": (0.10, 0.19, 0.22, 1.0),
    "aluminium": (0.20, 0.23, 0.24, 1.0),
    "wood": (0.25, 0.16, 0.10, 1.0),
    "shop_shutter": (0.10, 0.13, 0.14, 1.0),
    "roof_concrete": (0.43, 0.42, 0.38, 1.0),
    "tank": (0.38, 0.43, 0.42, 1.0),
}

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in list(bpy.data.collections):
        if collection.name != "Collection":
            bpy.data.collections.remove(collection)
    root = bpy.context.scene.collection
    for child in list(root.children):
        if child.name == "Collection":
            root.children.unlink(child)
            bpy.data.collections.remove(child)

def material(name, color, roughness=0.82, metallic=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = color
    mat.use_nodes = True
    bs = mat.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = color
    bs.inputs["Roughness"].default_value = roughness
    bs.inputs["Metallic"].default_value = metallic
    return mat

MATS = {}

def cube(name, location, scale, mat, bevel=0.0, collection=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(MATS[mat])
    if bevel > 0:
        mod = obj.modifiers.new("Soft masonry edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    if collection:
        for old in list(obj.users_collection):
            old.objects.unlink(obj)
        collection.objects.link(obj)
    return obj

def cylinder(name, location, radius, depth, mat, vertices=20, collection=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius,
        depth=depth, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(MATS[mat])
    if collection:
        for old in list(obj.users_collection):
            old.objects.unlink(obj)
        collection.objects.link(obj)
    return obj

def make_balcony(collection, x, floor_base, width, index):
    y = FRONT_Y - 0.82
    cube(f"Balcony_{index}_slab", (x, y, floor_base + 0.34),
         (width, 1.55, 0.18), "limestone", 0.035, collection)
    # Continuous top rail and slim vertical balusters.
    rail_z = floor_base + 1.05
    cube(f"Balcony_{index}_top_rail", (x, FRONT_Y - 1.55, rail_z),
         (width - 0.10, 0.065, 0.065), "aluminium", 0.018, collection)
    for side in (-1, 1):
        cube(f"Balcony_{index}_end_post_{side}",
             (x + side * (width - 0.12) * 0.5, FRONT_Y - 1.55,
              floor_base + 0.70), (0.075, 0.075, 0.72),
             "aluminium", 0.018, collection)
    count = max(7, int(width * 3.0))
    for i in range(count):
        px = x - (width - 0.24) * 0.5 + i * (width - 0.24) / (count - 1)
        cube(f"Balcony_{index}_baluster_{i:02d}",
             (px, FRONT_Y - 1.55, floor_base + 0.70),
             (0.035, 0.045, 0.66), "aluminium", 0.008, collection)

def make_window(collection, x, floor_base, width, height, index, balcony):
    z = floor_base + 1.78
    # Recessed dark reveal, glazing, split frame, sill and lintel.
    cube(f"Window_{index}_reveal", (x, FRONT_Y - 0.10, z),
         (width + 0.34, 2.12, height + 0.34), "shadow_reveal", 0.025, collection)
    cube(f"Window_{index}_glass", (x, FRONT_Y - 0.225, z),
         (width, 1.88, height), "glass_bluegrey", 0.012, collection)
    frame_y = FRONT_Y - 0.30
    for side in (-1, 1):
        cube(f"Window_{index}_jamb_{side}",
             (x + side * (width + 0.12) * 0.5, frame_y, z),
             (0.075, 0.10, height + 0.18), "limestone", 0.012, collection)
    cube(f"Window_{index}_lintel", (x, frame_y, z + height * 0.5 + 0.10),
         (width + 0.22, 0.12, 0.16), "limestone", 0.018, collection)
    cube(f"Window_{index}_sill", (x, frame_y - 0.02, z - height * 0.5 - 0.10),
         (width + 0.34, 0.30, 0.18), "limestone", 0.025, collection)
    cube(f"Window_{index}_mullion", (x, frame_y - 0.07, z),
         (0.055, 0.055, height), "aluminium", 0.01, collection)
    if balcony:
        make_balcony(collection, x, floor_base, width + 0.55, index)

def build():
    clear_scene()
    for name, color in PALETTE.items():
        MATS[name] = material("TRC_" + name, color,
            0.32 if name == "glass_bluegrey" else 0.86,
            0.35 if name == "aluminium" else 0.05 if name == "glass_bluegrey" else 0.0)

    collection = bpy.data.collections.new(COLLECTION_NAME)
    bpy.context.scene.collection.children.link(collection)

    # Stepped, offset massing: the upper side bay is intentionally asymmetric.
    cube("Main_masonry_volume", (-1.0, 0.0, FLOOR_H * FLOORS * 0.5),
         (13.5, DEPTH, FLOOR_H * FLOORS), "plaster_sand", 0.035, collection)
    cube("Right_setback_volume", (6.0, 0.35, FLOOR_H * 3.9),
         (3.4, 10.1, FLOOR_H * 3.9), "plaster_light", 0.035, collection)
    cube("Left_ground_floor_pier", (-6.25, 0.0, 1.55),
         (3.0, DEPTH, 3.1), "plaster_warm", 0.025, collection)

    # Shopfront: broad shutter and fascia, with a separate residential door.
    cube("Shop_recess", (-3.55, FRONT_Y - 0.12, 1.45),
         (4.4, 0.20, 2.65), "shadow_reveal", 0.015, collection)
    cube("Shop_roller_shutter", (-3.55, FRONT_Y - 0.245, 1.43),
         (4.05, 0.08, 2.34), "shop_shutter", 0.018, collection)
    for i in range(13):
        cube(f"Shutter_slats_{i:02d}", (-3.55, FRONT_Y - 0.30, 0.42 + i * 0.17),
             (4.0, 0.035, 0.025), "aluminium", 0.006, collection)
    cube("Shop_fascia", (-3.55, FRONT_Y - 0.32, 2.95),
         (4.7, 0.32, 0.48), "plaster_light", 0.025, collection)
    cube("Residential_door_recess", (3.05, FRONT_Y - 0.12, 1.40),
         (2.05, 0.20, 2.72), "shadow_reveal", 0.015, collection)
    cube("Residential_door", (3.05, FRONT_Y - 0.26, 1.42),
         (1.55, 0.12, 2.42), "wood", 0.025, collection)
    cylinder("Door_handle", (3.58, FRONT_Y - 0.34, 1.42), 0.045, 0.06,
             "aluminium", 12, collection).rotation_euler[1] = math.pi / 2

    # Ground-floor stone band and upper floor cornice lines.
    cube("Ground_floor_plinth", (-1.0, FRONT_Y - 0.20, 0.28),
         (13.6, 0.38, 0.42), "limestone", 0.025, collection)
    for floor in range(1, FLOORS):
        base = floor * FLOOR_H
        cube(f"Floor_{floor}_string_course", (-1.0, FRONT_Y - 0.20, base + 0.08),
             (13.7, 0.34, 0.18), "limestone", 0.025, collection)
        # Three bays with alternating widths and a non-uniform balcony rhythm.
        bays = [(-5.1, 1.65), (-1.35, 2.05), (3.1, 1.75)]
        for bay, (x, width) in enumerate(bays):
            balcony = ((floor + bay) % 3 != 1)
            make_window(collection, x, base, width, 2.05,
                        f"F{floor}_B{bay}", balcony)
        # Selected split AC units and drain/conduit details.
        if floor in (2, 4):
            for x in (-6.1, 5.3):
                cube(f"AC_F{floor}_{x}", (x, FRONT_Y - 0.53, base + 1.35),
                     (0.72, 0.52, 0.42), "aluminium", 0.055, collection)
                cube(f"AC_grille_F{floor}_{x}", (x, FRONT_Y - 0.82, base + 1.35),
                     (0.40, 0.025, 0.25), "shadow_reveal", 0.01, collection)

    # Pilasters and a restrained cornice articulate the facade silhouette.
    for x in (-7.55, 5.55):
        cube(f"Facade_pilaster_{x}", (x, FRONT_Y - 0.13, 8.0),
             (0.22, 0.30, 15.8), "limestone", 0.025, collection)
    cube("Roof_front_cornice", (-1.0, FRONT_Y - 0.24, FLOOR_H * FLOORS + 0.12),
         (13.8, 0.48, 0.28), "limestone", 0.035, collection)

    # Roof parapet, stair headhouse, water tanks and service pipes.
    cube("Roof_slab", (-1.0, 0.0, FLOOR_H * FLOORS + 0.08),
         (13.5, DEPTH, 0.20), "roof_concrete", 0.02, collection)
    cube("Front_parapet", (-1.0, FRONT_Y + 0.05, FLOOR_H * FLOORS + 0.70),
         (13.7, 0.30, 1.25), "plaster_light", 0.025, collection)
    cube("Stair_headhouse", (-4.2, 2.1, FLOOR_H * FLOORS + 1.35),
         (3.2, 3.8, 2.5), "plaster_warm", 0.03, collection)
    for idx, (x, y, radius, height) in enumerate(((-0.2, 2.6, 0.68, 1.45),
                                                   (2.1, 3.2, 0.56, 1.25))):
        cylinder(f"Roof_water_tank_{idx}", (x, y, FLOOR_H * FLOORS + 0.22 + height * 0.5),
                 radius, height, "tank", 24, collection)
        cylinder(f"Roof_tank_lid_{idx}", (x, y, FLOOR_H * FLOORS + 0.22 + height),
                 radius * 1.02, 0.08, "aluminium", 24, collection)
    cube("Roof_service_pipe", (5.0, 3.7, FLOOR_H * FLOORS + 1.2),
         (0.10, 0.10, 2.2), "aluminium", 0.015, collection)

    # Keep every mesh under one collection and one clean import pivot.
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=(0.0, 0.0, 0.0))
    root = bpy.context.object
    root.name = "TRC_Alexandria_Walkup_01_ROOT"
    for old in list(root.users_collection):
        old.objects.unlink(root)
    collection.objects.link(root)
    for obj in list(collection.objects):
        if obj != root:
            obj.parent = root

    # Set asset metadata and export only this collection.
    root["asset_id"] = "alexandria_walkup_01"
    root["asset_type"] = "alexandria_residential_mixed_use"
    root["front_direction"] = "-Y"
    root["units"] = "metres"
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    bpy.context.view_layer.objects.active = root
    os.makedirs(OUT_DIR, exist_ok=True)
    for obj in list(collection.objects):
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    if not os.path.isfile(OUT_GLB) or os.path.getsize(OUT_GLB) <= 0:
        raise RuntimeError("GLB export did not create a non-empty file")
    print("EXPORTED_ALEXANDRIA_WALKUP:", OUT_GLB)
    print("EXPORTED_BYTES:", os.path.getsize(OUT_GLB))

if __name__ == "__main__":
    build()
