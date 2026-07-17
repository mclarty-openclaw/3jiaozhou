#!/usr/bin/env python3
"""Normalize, budget, add collision, and export a game-ready GLB in Blender."""

import argparse
import json
import pathlib
import sys


try:
    import bpy
    from mathutils import Vector
except ImportError:
    print(json.dumps({"status": "blocked", "reason": "Blender bpy module is unavailable"}))
    raise SystemExit(2)


def _arguments():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=pathlib.Path, required=True)
    parser.add_argument("--required-lods", type=int, default=2, choices=(1, 2, 3))
    parser.add_argument("--max-triangles", default="12000,6000,2500")
    parser.add_argument("--max-materials", type=int, default=2)
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parsed = parser.parse_args(arguments)
    parsed.max_triangles = [int(value) for value in parsed.max_triangles.split(",")]
    if len(parsed.max_triangles) != 3 or any(value <= 0 for value in parsed.max_triangles):
        parser.error("--max-triangles requires three positive comma-separated limits")
    return parsed


def _blocked(reason, **details):
    print(json.dumps({"status": "blocked", "reason": reason, **details}, sort_keys=True))
    raise SystemExit(2)


def _lod_for_name(name):
    upper_name = name.upper()
    for index in range(3):
        if f"LOD{index}" in upper_name:
            return index
    return None


def _triangle_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def _activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


args = _arguments()
all_mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
if not all_mesh_objects:
    _blocked("no mesh objects in Blender scene")

collision_objects = [
    obj for obj in all_mesh_objects
    if obj.name.lower().endswith("-col") or obj.name.lower().endswith("-convcol")
]
mesh_objects = [obj for obj in all_mesh_objects if obj not in collision_objects]
untagged = [obj.name for obj in mesh_objects if _lod_for_name(obj.name) is None]
if untagged:
    _blocked("untagged mesh objects would bypass LOD budgets", objects=untagged)

bpy.context.scene.unit_settings.system = "METRIC"
bpy.context.scene.unit_settings.scale_length = 1.0
for obj in mesh_objects:
    _activate(obj)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for index in range(len(obj.data.materials) - 1, -1, -1):
        if obj.data.materials[index] is None:
            obj.data.materials.pop(index=index)

objects_by_lod = {
    index: [obj for obj in mesh_objects if _lod_for_name(obj.name) == index]
    for index in range(3)
}
missing_lods = [index for index in range(args.required_lods) if not objects_by_lod[index]]
if missing_lods:
    _blocked("missing required LOD meshes", lods=missing_lods)

for lod, objects in objects_by_lod.items():
    total = sum(_triangle_count(obj) for obj in objects)
    limit = args.max_triangles[lod]
    if total <= limit:
        continue
    ratio = limit / float(total)
    for obj in objects:
        _activate(obj)
        modifier = obj.modifiers.new(name=f"BudgetDecimateLOD{lod}", type="DECIMATE")
        modifier.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=modifier.name)

triangles_by_lod = {
    lod: sum(_triangle_count(obj) for obj in objects)
    for lod, objects in objects_by_lod.items()
}
for lod, triangles in triangles_by_lod.items():
    if triangles > args.max_triangles[lod]:
        _blocked("decimation did not meet triangle budget", lod=lod, triangles=triangles)

materials = {
    slot.material.name
    for obj in mesh_objects
    for slot in obj.material_slots
    if slot.material is not None
}
if len(materials) > args.max_materials:
    _blocked("material slots exceed budget", materials=len(materials), maximum=args.max_materials)

lod0_objects = objects_by_lod[0]
world_corners = [obj.matrix_world @ Vector(corner) for obj in lod0_objects for corner in obj.bound_box]
minimum = Vector((
    min(corner.x for corner in world_corners),
    min(corner.y for corner in world_corners),
    min(corner.z for corner in world_corners),
))
maximum = Vector((
    max(corner.x for corner in world_corners),
    max(corner.y for corner in world_corners),
    max(corner.z for corner in world_corners),
))
bpy.context.scene.cursor.location = Vector(((minimum.x + maximum.x) / 2, (minimum.y + maximum.y) / 2, minimum.z))
for obj in lod0_objects:
    _activate(obj)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

if not collision_objects:
    center = (minimum + maximum) / 2
    size = maximum - minimum
    bpy.ops.mesh.primitive_cube_add(location=center)
    collision = bpy.context.active_object
    collision.name = "Asset-col"
    collision.scale = Vector((max(size.x / 2, 0.01), max(size.y / 2, 0.01), max(size.z / 2, 0.01)))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    collision.display_type = "WIRE"
    collision_objects = [collision]

args.output.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
export_objects = mesh_objects + collision_objects
for obj in export_objects:
    obj.select_set(True)
    if obj.parent and obj.parent.type == "ARMATURE":
        obj.parent.select_set(True)
bpy.context.view_layer.objects.active = mesh_objects[0]
bpy.ops.export_scene.gltf(
    filepath=str(args.output),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
)

output_path = args.output
if not output_path.is_file() or output_path.stat().st_size <= 0:
    _blocked("GLB export did not create a non-empty output", output=str(output_path))
print(json.dumps({
    "status": "ok",
    "output": str(output_path),
    "mesh_objects": len(mesh_objects),
    "triangles_lod0": triangles_by_lod[0],
    "triangles_lod1": triangles_by_lod[1],
    "triangles_lod2": triangles_by_lod[2],
    "materials": len(materials),
    "lod_count": sum(1 for triangles in triangles_by_lod.values() if triangles > 0),
    "file_size": output_path.stat().st_size,
}, sort_keys=True))
