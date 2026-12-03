"""LOOK-REAL-001: plateau-bridge の都市の束（.tar.zst）から buildings.parquet と manifest.json だけを取り出す
（plateau-creative-mcp の ArtifactDownloader と同じ。ほかのファイルは書かない）。
使い方: python -I extract_bundle.py <plateau-40130-2024-v1.tar.zst> <出力フォルダ>
先に、束の sha256 が https://raw.githubusercontent.com/pixelx-jp/plateau-bridge/main/distribution/index.json と同じことを確かめる。
"""
import sys, tarfile, zstandard, os
src, dst = sys.argv[1], sys.argv[2]
keep = {"buildings.parquet", "manifest.json"}
with open(src, "rb") as f:
    r = zstandard.ZstdDecompressor().stream_reader(f)
    with tarfile.open(fileobj=r, mode="r|") as t:
        for m in t:
            base = m.name.lstrip("./")
            if base in keep and m.isfile():
                out = os.path.join(dst, base)
                with open(out, "wb") as o:
                    o.write(t.extractfile(m).read())
                print("wrote", out, m.size)
            else:
                print("skip", m.name)
