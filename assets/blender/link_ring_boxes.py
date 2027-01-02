"""EXPAND-AREAS-003: 500 m の歩行範囲に入る店周辺の遠景から、建物の当たりを取る。
blender --background --factory-startup --python link_ring_boxes.py -- <pack folder> <ground folder>
"""
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix


def components(obj):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    # FBX は 1/13 の studs、読み込み時に cm → m。UV 境界で分かれた点を戻す。
    mesh.transform(obj.matrix_world)
    mesh.transform(Matrix.Scale(100 * 13 * 0.28, 4))
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=0.01)
    for vertex in mesh.verts:
        if vertex.tag:
            continue
        vertex.tag = True
        connected = [vertex]
        for current in connected:
            for edge in current.link_edges:
                neighbor = edge.other_vert(current)
                if not neighbor.tag:
                    neighbor.tag = True
                    connected.append(neighbor)
        yield np.array([v.co for v in connected])
    mesh.free()


def box(points):
    # Blender の北は +Y。地面に接する頂点を各辺の向きに投影し、最小面積の箱を選ぶ。
    footprint = points[points[:, 2] < 0.1, :2]
    height = points[:, 2].max()
    if len(footprint) < 3 or height < 1:
        return None
    diffs = footprint[:, None, :] - footprint[None, :, :]
    angles = np.arctan2(diffs[..., 1], diffs[..., 0]).ravel()
    dirs = np.column_stack((np.cos(angles), np.sin(angles)))
    along = footprint @ dirs.T
    across = footprint @ np.column_stack((-dirs[:, 1], dirs[:, 0])).T
    widths, depths = np.ptp(along, axis=0), np.ptp(across, axis=0)
    i = np.argmin(widths * depths)
    if min(widths[i], depths[i]) < 1:
        return None
    c, s = dirs[i]
    a = (along[:, i].min() + along[:, i].max()) / 2
    b = (across[:, i].min() + across[:, i].max()) / 2
    x, z = a * c - b * s, -(a * s + b * c)
    if max(abs(x), abs(z)) > 250:
        return None
    # 凹形の建物では外接箱の角が歩道にはみ出すので当たりを内側へ寄せる。
    inset = 0.88
    return [round(float(v), 3) for v in (x, z, widths[i] * inset, depths[i] * inset, height, math.degrees(angles[i]))]


def main():
    if not bpy.app.background:
        raise RuntimeError("別の Blender プロセスで --background --factory-startup を指定してください")
    source, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
    for area in ("ohashi", "arae"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.wm.fbx_import(filepath=str((source / f"store_area_{area}.fbx").resolve()))
        boxes = []
        for obj in bpy.data.objects:
            if not obj.name.startswith(f"sr_{area}_"):
                continue
            for points in components(obj):
                bounds = box(points)
                if bounds:
                    boxes.append(bounds)
        if not boxes:
            raise ValueError(f"{area}: 遠景の建物が無い")
        (output / f"{area}_ring.json").write_text(json.dumps(boxes), encoding="utf-8")
        print(area, len(boxes), "boxes")


if __name__ == "__main__":
    main()
