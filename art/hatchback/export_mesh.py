"""将 Blender 车身和共用车轮的平面着色数据传给 Godot。"""
import json
from pathlib import Path

import bpy


def triangles(name):
    mesh = bpy.data.objects[name].data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        color = mesh.materials[tri.material_index].diffuse_color
        rgb = [round(channel ** (1 / 2.2) * 255) for channel in color[:3]]
        points = []
        for index in reversed(tri.vertices):
            x, y, z = mesh.vertices[index].co
            points.append([x, z, -y])
        yield [bytes(rgb).hex(), *points]


data = {name.lower(): list(triangles(name)) for name in ("Body", "Wheel")}
path = Path(bpy.data.filepath).with_suffix(".json")
path.write_text(json.dumps(data), encoding="utf-8")
