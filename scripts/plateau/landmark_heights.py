"""LOOK-REAL-001: PLATEAU（国交省・CC BY 4.0「(c) Project PLATEAU / MLIT」）の福岡市の建物データから、名所の場所の近くの、いちばん高い建物を出す。
使い方: python -I landmark_heights.py <buildings.parquet>（extract_bundle.py で取り出したもの。duckdb が要る）
データ（約 306 MB）は Git に入れない。docs/proposals/LOOK_REAL_2026-12-03.md を参照。
"""
import os
import duckdb, math, sys, json
P = sys.argv[1]
S = { # name: (lat, lon, radius m)
 "one(ONE FUKUOKA)": (33.5913,130.3990,70), "station(JR博多シティ)": (33.5898,130.4206,120), "market(長浜鮮魚市場)": (33.5993,130.3868,150),
 "ctower(空港の管制塔あたり)": (33.5862,130.4470,500), "terminal(空港国内線)": (33.5859,130.4500,400), "dome(ドーム)": (33.5953,130.3622,150),
 "seatower(福岡タワー)": (33.5933,130.3515,60), "porttower(博多ポートタワー)": (33.6036,130.4045,60), "canal(キャナルシティ)": (33.5893,130.4110,150),
 "ezo(ドームのとなり)": (33.5948,130.3630,150), "museum(市博物館)": (33.5880,130.3530,120), "mall(マークイズ)": (33.5918,130.3590,120),
 "twin(天神の塔?)": (33.5895,130.3995,100), "redbrick(赤煉瓦)": (33.5939,130.4027,40), "pagoda(東長寺)": (33.5960,130.4128,60),
}
c = duckdb.connect()
c.sql(f"create view b as select centroid_lat lat, centroid_lon lon, coalesce(measuredHeight,height) h, floors_above f from '{P}'")
res = {}
for k,(la,lo,r) in S.items():
    dlat=r/111320; dlon=r/(111320*math.cos(math.radians(la)))
    rows = c.sql(f"select round(h,1), f from b where lat between {la-dlat} and {la+dlat} and lon between {lo-dlon} and {lo+dlon} and h is not null order by h desc limit 3").fetchall()
    res[k]=rows; print(k, rows)
json.dump(res, open(os.path.join(os.path.dirname(P),"landmark_heights.json"),"w",encoding="utf-8"), ensure_ascii=False, indent=1)
