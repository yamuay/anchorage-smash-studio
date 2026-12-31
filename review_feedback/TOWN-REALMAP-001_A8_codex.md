bd003db1d6dc69198537feb86a785146178eb27b398198ae69ae386b21a669e8

### A7 の再判定

- **REJECTED-OK** — P1 定数の削除。`M`、`EAST`、`NORTH` は差分の前後に存在します。
- **PARTIAL** — P1 壊れた経路。街の採用前に `RealTraffic.valid()` が走りますが、車両がすべて消えるデータも通ります。下記の指摘に再現例を示します。
- **FIXED** — P2 `Workspace.Fukuoka` の残存。`RealCity.build()` が `nil` を返すと、`FukuokaTown.luau:550` で残った街を削除してから旧市街を構築します。
- **FIXED** — P2 30 秒のタイムアウト。`RealTraffic.read()` は時間制限なしで `StringValue` の到着を待ちます。

### プレイヤーに影響する指摘

**P1 — `src/shared/RealTraffic.luau:43` — 車も電車も出ないデータで実景の街を採用する**

- **問題**　`vehicles` と `tracks` はテーブル型なら空でも検証を通ります。実景の街を採用した後、クライアントが生成する乗り物はゼロになります。
- **再現**　正常な `Traffic` の全道路で `vehicles` を `[]`、全鉄道路線で `tracks` を `[]` にして `ENABLED=true` で起動します。ほかの値はそのままにします。`RealCity.luau:441` の検証を通り、`TownTraffic.luau:445` 以降の車両生成ループが一度も走りません。
- **修正**　`RealTraffic.valid()` で車両と線路の有効件数を確認し、必要な交通手段が欠けていれば、街を採用する前に `false` を返してください。
- **確認区分**　静的に確認済み。Studio での再現は未実施です。

指定された扉・名所・経路の数値について、`src` に残る新たな箇所は見つかりませんでした。`ENABLED=false` で削除済みファイルを要求する経路や、初回の `load()` より先に名所を読み取ってプレイヤーに影響する経路も見つかりませんでした。通常参加・途中参加ともに、クライアントは `TrafficOrigin` の変更時と初期化時に属性を読みます。

Studio MCP、Local Server 複数クライアント、実機はいずれも **NOT RUN** です。通信遅延時の動作と公開用 place 内のデータ有無は未確認です。

**判定 FAIL**