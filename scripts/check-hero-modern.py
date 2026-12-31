#!/usr/bin/env python3
"""HERO-MODERN-001: 名所の部品の表（assets/meshes/hero_modern/hero_modern_assets.json）が、FBX・画像・manifest と合うかを見る。

    python scripts/check-hero-modern.py

見ること: 部品 18 こがそろう・FBX の sha256・FBX の中のメッシュの名前と三角形の数と外わく・三角形の上限・画像の組・当たりが外わくの中・
使わない番号がまざっていない・manifest の番号と sha256・PLATEAU のクレジット・個人の名前やフォルダが FBX に無い。
Studio も Blender も使わない。1 つでも合わなければ exit 1。
"""
import hashlib
import json
import os
import math
import re
import struct
import sys
import zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
LIMIT = {"hero_canal": 9000}  # 運河のまちは 3 棟なので、ここだけ多い
KITS = {"hero_" + n for n in ("cityhall stepgreen asiaart sunpalace canal canal_g station one museum kokusai dome ezo seatower marizon shipgarden shipgarden_g kego kego_g").split()}
CREDIT = "3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省（https://www.geospatial.jp/ckan/dataset/plateau-40130-fukuoka-shi-2024）を加工して作成"
LICENSE = "CC-BY-4.0（PLATEAU Site Policy・PLATEAU から作った部分）。ほかは自作（CC0-1.0）"
PLAIN = ("color", "normal", "roughness")  # 金属の画像が無い組 = 金属ではない
IMAGES = {
    "heromodern": ("hero_modern/hero_modern", PLAIN + ("metalness",)), "herobrick": ("hero_redbrick/hero_brick", PLAIN),
    "herotrim": ("hero_redbrick/hero_trim", PLAIN + ("metalness",)), "heropave": ("hero_modern/hero_pave", PLAIN),
    "herogravel": ("hero_modern/hero_gravel", PLAIN), "herometal": ("hero_modern/hero_metal", PLAIN + ("metalness",)),
}
MOVES = ("Lcl", "Geometric", "PreRot", "PostRot", "RotationPivot", "RotationOffset", "ScalingPivot", "ScalingOffset")
SUFFIX = {"brick": "herobrick", "pave": "heropave", "gravel": "herogravel", "metal": "herometal"}  # hero_modern_low.py の material() と同じ決まり


def texture_set(kit, mesh):
    if mesh == kit:
        return "herotrim" if kit in ("hero_kego", "hero_kego_g") else "heromodern"
    return SUFFIX.get(mesh[len(kit) + 1:]) if mesh.startswith(kit + "_") else None


def fbx_nodes(b, o, end):
    """FBX（7400 の形）の節を順に返す: (名前, 値, 子)"""
    while o + 13 <= end:
        stop, count, _ = struct.unpack_from("<III", b, o)
        if not stop:
            return
        q = o + 13 + b[o + 12]
        name, values = b[o + 13:q].decode(), []
        for _ in range(count):
            t = chr(b[q])
            q += 1
            if t in "SR":
                n = struct.unpack_from("<I", b, q)[0]
                values.append(b[q + 4:q + 4 + n])
                q += 4 + n
            elif t in "fdlib":
                n, packed, size = struct.unpack_from("<III", b, q)
                data = b[q + 12:q + 12 + size]
                values.append(struct.unpack(f"<{n}{t.replace('l', 'q').replace('b', '?')}", zlib.decompress(data) if packed else data))
                q += 12 + size
            else:
                form = {"Y": "<h", "C": "<?", "I": "<i", "F": "<f", "D": "<d", "L": "<q"}[t]
                values.append(struct.unpack_from(form, b, q)[0])
                q += struct.calcsize(form)
        yield name, values, list(fbx_nodes(b, q, stop)) if q < stop else []
        o = stop


def fbx_meshes(b):
    """FBX の中のメッシュ: {名前: (三角形の数, 点のならび, 面の点の番号)}"""
    if struct.unpack_from("<I", b, 23)[0] != 7400:
        raise ValueError("FBX 7400 ではない")
    out, shapes, models, links = {}, {}, {}, []
    for name, _, children in fbx_nodes(b, 27, len(b)):
        links += [tuple(v[1:3]) for kind, v, _ in children if name == "Connections" and kind == "C" and v[0] == b"OO"]
        for kind, values, inner in children if name == "Objects" else []:
            if kind == "Model":  # 置く時に直す「Z のまわりに 180 度」のほかに、動き・大きさ・回転が付いていないこと
                moves = {}
                for item in inner:
                    for prop in item[2] if item[0] == "Properties70" else []:
                        key = prop[1][0].decode()
                        if key.startswith(MOVES):
                            moves[key] = tuple(abs(round(x, 3)) for x in prop[1][4:])
                if values[2] != b"Mesh" or moves != {"Lcl Rotation": (0.0, 0.0, 180.0)}:
                    raise ValueError(f"FBX の置き方が決まりとちがう: {values[1][:40]} {moves}")
                models[values[0]] = values[1].split(b"\0")[0].decode()
            if kind == "Geometry":
                part = {c[0]: c[1] for c in inner}
                index = part["PolygonVertexIndex"][0]
                faces = sum(i < 0 for i in index)
                title = values[1].split(b"\0")[0].decode()
                if title in out:
                    raise ValueError(f"FBX に同じ名前のメッシュが 2 つある: {title}")
                out[title] = (len(index) - 2 * faces, part["Vertices"][0], index)
                shapes[values[0]] = title
    for shape, title in shapes.items():  # Studio で見える名前は Model の名前。形と 1 対 1 で、同じ名前であること
        owners = [models.get(parent) for child, parent in links if child == shape]
        if owners != [title]:
            raise ValueError(f"FBX のメッシュ {title} の持ち主が {owners}")
    for model, title in models.items():  # 親が別のメッシュだと、親の回転まで重なる
        if [parent for child, parent in links if child == model] != [0]:
            raise ValueError(f"FBX の Model {title} が、いちばん上に無い")
    if len(models) != len(shapes):
        raise ValueError(f"FBX の Model {len(models)} とメッシュ {len(shapes)} の数がちがう")
    return out


def main():
    bad = []

    def need(ok, text):
        if not ok:
            bad.append(text)

    def load(*path):
        with open(os.path.join(ROOT, *path), encoding="utf-8") as f:
            return json.load(f)

    def read(path):
        with open(os.path.join(ROOT, path), "rb") as f:
            return f.read()

    table, manifest = load("meshes", "hero_modern", "hero_modern_assets.json"), load("manifest.json")
    entries = {}
    for item in manifest["meshes"]:
        entries.setdefault(item.get("path"), []).append(item)
    need(set(table["kits"]) == KITS, f"部品の名前が決まりとちがう: {sorted(set(table['kits']) ^ KITS)}")
    mine = {p for p in entries if p and p.startswith("meshes/hero_modern/")}
    need(mine == {f"meshes/hero_modern/{n}.fbx" for n in KITS}, f"manifest の部品が決まりとちがう: {sorted(mine ^ {f'meshes/hero_modern/{n}.fbx' for n in KITS})}")
    old, ids = set(table["old_do_not_use"]), []
    for name, kit in table["kits"].items():
        path = f"meshes/hero_modern/{name}.fbx"
        need(os.path.exists(os.path.join(ROOT, path)), f"{name}: FBX が無い")
        if not os.path.exists(os.path.join(ROOT, path)):
            continue
        data = read(path)
        digest = hashlib.sha256(data).hexdigest()
        need(digest == kit["sha256"], f"{name}: FBX の sha256 が表とちがう")
        need(not re.search(rb"(?i)[A-Z]:[\\/]+Users[\\/]", data), f"{name}: FBX に個人のフォルダの名前がある")
        need(0 < kit["triangles"] <= LIMIT.get(name, 6000), f"{name}: 三角形 {kit['triangles']}")
        real = fbx_meshes(data)
        need(set(real) == set(kit["meshes"]), f"{name}: FBX のメッシュ {sorted(real)} が表とちがう")
        need(sum(n for n, _, _ in real.values()) == kit["triangles"], f"{name}: FBX の三角形 {sum(n for n, _, _ in real.values())} が表とちがう")
        boxes = {m: ([min(v[a::3]) for a in range(3)], [max(v[a::3]) for a in range(3)]) for m, (_, v, _) in real.items()}
        boxes[name + "（全体）"] = ([min(b[0][a] for b in boxes.values()) for a in range(3)], [max(b[1][a] for b in boxes.values()) for a in range(3)])
        for part, box in boxes.items():  # メッシュごとと、全体の外わく
            info = kit["meshes"].get(part, kit)
            if not all(isinstance(info.get(k), list) and len(info[k]) == 3 and all(type(x) in (int, float) and math.isfinite(x) for x in info[k]) for k in ("min_studs", "max_studs")):
                need(False, f"{part}: 外わくが 3 つの数ではない")
                continue
            need(all(abs(x - y) < 0.002 for k, b in zip(("min_studs", "max_studs"), box) for x, y in zip(info[k], b)), f"{part}: FBX の外わくが表とちがう {box}")
        ids.append(kit["model"])
        for mesh, info in kit["meshes"].items():
            need(info["set"] in table["sets"] and info["set"] == texture_set(name, mesh), f"{mesh}: 画像の組 {info['set']} がちがう")
            need(all(a <= b for a, b in zip(info["min_studs"], info["max_studs"])), f"{mesh}: 外わくが逆")
        size = [(b - a) * 3.64 for a, b in zip(*boxes[name + "（全体）"])]
        need(len(kit["size_m"]) == 3 and all(abs(a - b) < 0.02 for a, b in zip(kit["size_m"], size)), f"{name}: 実寸 {kit['size_m']} が FBX とちがう")
        lo, hi = boxes[name + "（全体）"]  # 表ではなく FBX の外わく
        need(bool(kit["colliders"]) != (name == "hero_canal_g"), f"{name}: 当たりの有る無しが決まりとちがう")  # 運河の遊歩道だけ、当たりを置かない（街の地面が受ける）
        for c in kit["colliders"]:
            # 当たりの x・y・z は、メッシュの x・高さ z・奥行き y
            need(all(c[k][0] < c[k][1] for k in "xyz" if k in c) and c.get("d", 1) > 0, f"{name}: 当たりの大きさが 0 か逆 {c}")  # 回す前の数
            box = c
            if c["k"] == "cyl":  # at = まん中（x, z）・d = 直径
                (x, z), r = c["at"], c["d"] / 2
                box = {"x": [x - r, x + r], "y": c["y"], "z": [z - r, z + r]}
            elif c.get("yaw"):  # まん中のまわりに回した時の外わく（Town13.luau の addColliders と同じ）
                t = math.radians(c["yaw"])
                (x, z), (w, d) = [[(c[k][0] + c[k][1]) / 2 for k in "xz"], [(c[k][1] - c[k][0]) / 2 for k in "xz"]]
                hx, hz = w * abs(math.cos(t)) + d * abs(math.sin(t)), w * abs(math.sin(t)) + d * abs(math.cos(t))
                box = {"x": [x - hx, x + hx], "y": c["y"], "z": [z - hz, z + hz]}
            need(c["k"] in ("box", "cyl"), f"{name}: 知らない当たり {c['k']}")
            for axis, i in (("x", 0), ("y", 2), ("z", 1)):
                a, b = box[axis]
                need(a < b, f"{name}: 当たりの {axis} が逆 {c}")
                need(a >= lo[i] - 0.15 and b <= hi[i] + 0.15, f"{name}: 当たりが外わくの外 {axis} {box[axis]}")
        found = entries.get(path, [])
        need(len(found) == 1, f"{name}: manifest に {len(found)} 件")
        for m in found:
            need(m["roblox_asset_id"] == f"rbxassetid://{kit['model']}", f"{name}: manifest の番号がちがう")
            need(m["sha256"] == digest and m["tri_count"] == kit["triangles"] and m["mesh_count"] == len(kit["meshes"]) and m["collision"] == "separate", f"{name}: manifest の sha256・三角形・メッシュの数・当たりの種類がちがう")
            need(m["source"].get("attribution") == CREDIT and m["source"].get("license") == LICENSE, f"{name}: PLATEAU のクレジットかライセンスが決まりとちがう")
    listed = {}
    for part in manifest.values():
        for m in part if isinstance(part, list) else []:
            if m.get("roblox_asset_type") == "Image":
                listed.setdefault(m["path"], []).append(m)
    images, contents = set(), {}
    need(set(table["sets"]) == set(IMAGES), f"画像の組が決まりとちがう: {sorted(set(table['sets']) ^ set(IMAGES))}")
    for group, (folder, channels) in IMAGES.items():
        have = table["sets"].get(group, {})
        need({c for c, i in have.items() if i} == set(channels), f"{group}: 画像の種類 {sorted(have)} が決まりとちがう")
        for channel in channels:  # どの組のどの種類が、どのファイルの番号か、まで合わせる
            path = f"textures/{folder}_{channel}.png"
            found = listed.get(path, [])
            need(len(found) == 1, f"{path}: manifest に {len(found)} 件")
            for m in found:
                need(m["roblox_asset_id"] == f"rbxassetid://{have.get(channel)}", f"{group}.{channel}: 番号が {path} とちがう")
                digest = hashlib.sha256(read(path)).hexdigest()
                need(digest == m["sha256"], f"{path}: sha256 がちがう")
                need(contents.setdefault(m["roblox_asset_id"], digest) == digest, f"{path}: 中身のちがう画像と同じ番号")
            images.add(path)
    need(table["remove"] == ["lm_cityhall_g", "lm_kego_g", "lm_shipgarden_g"], f"外す部品の名前 {table['remove']}")
    need(all(type(i) is int and i > 0 for i in [*ids, *old]), "番号が正の整数ではない")
    need(len(set(ids)) == len(ids), "同じ番号の部品がある")
    need(not old & set(ids), "使わない番号が残っている")
    for line in bad:
        print("NG", line)
    print(f"{'FAIL' if bad else 'OK'} 部品 {len(ids)}・画像 {len(images)}・三角形 {sum(k['triangles'] for k in table['kits'].values())}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
