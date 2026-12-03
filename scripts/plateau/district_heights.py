"""LOOK-REAL-001: PLATEAU（国交省・CC BY 4.0「(c) Project PLATEAU / MLIT」）の福岡市の建物データから、地区ごとの建物の高さ（中央・75%・90%・最大）を出す。
使い方: python -I district_heights.py <buildings.parquet>（extract_bundle.py で取り出したもの。duckdb が要る）
データ（約 306 MB）は Git に入れない。docs/proposals/LOOK_REAL_2026-12-03.md を参照。
"""
import os
import duckdb, math, json, sys
P = sys.argv[1]
D = {
 "nagahama_gym": (33.5960,130.3880), "tenjin": (33.5903,130.3989), "nakasu": (33.5935,130.4048),
 "hakata_old_gion": (33.5946,130.4120), "hakata_station": (33.5897,130.4207), "canal_city": (33.5895,130.4110),
 "ohori_east": (33.5860,130.3800), "momochi": (33.5933,130.3540), "dazaifu": (33.5190,130.5340), "airport_terminal": (33.5859,130.4440),
}
c = duckdb.connect()
c.sql(f"create view b as select centroid_lat lat, centroid_lon lon, coalesce(measuredHeight, height) h, floors_above f, usage from '{P}' where coalesce(measuredHeight,height) > 0")
out = {}
for k,(la,lo) in D.items():
    r = 300
    dlat = r/111320; dlon = r/(111320*math.cos(math.radians(la)))
    q = f"""select count(*) n, quantile_cont(h,0.5) p50, quantile_cont(h,0.75) p75, quantile_cont(h,0.9) p90, max(h) mx,
      quantile_cont(f,0.5) f50 from b where lat between {la-dlat} and {la+dlat} and lon between {lo-dlon} and {lo+dlon}"""
    row = c.sql(q).fetchall()[0]
    out[k] = dict(zip(["n","p50","p75","p90","max","floors_p50"], [round(x,1) if isinstance(x,float) else x for x in row]))
    print(k, out[k])
json.dump(out, open(os.path.join(os.path.dirname(P),"district_heights.json"),"w",encoding="utf-8"), indent=1)
