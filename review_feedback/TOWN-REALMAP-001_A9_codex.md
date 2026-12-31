ab0caee1228b20ca95df23b084e68618dd9cca15aedb412a94ec1baa43d48dd2

**前回の P1 は FIXED**。`src/shared/RealTraffic.luau:38` で空の `roads`、`rails`、`vehicles`、`tracks`、未知の車種、1両未満の列車を拒否することを静的に確認しました。

### P1｜`src/shared/RealTraffic.luau:56`、`src/client/TownTraffic.luau:507`

**問題**　列車の運行周期 `period` とサンプル間隔 `dt` は、ゼロでも検証を通ります。実景の街が採用された後、クライアントの `lerpSample()` がゼロで剰余または除算を行い、サンプルを取得できず列車の描画更新が失敗します。旧市街への切り替えも起きません。

**再現**　正常な `Traffic` の先頭の `rails[1].period` だけを `0` にして `ENABLED=true` で起動し、列車の描画範囲に入ります。`dt=0` でも同様です。

**修正**　`RealTraffic.valid()` の数値検証後に `r.period > 0` と `r.dt > 0` を必須にし、どちらかを満たさなければ `false` を返してください。

**確認区分**　検証通過と描画処理の失敗経路は静的に確認済みです。Studio MCP、Local Server 複数クライアント、実機はすべて **NOT RUN** です。

指定された派生座標・経路の `src` への残存や、無効時に削除済み JSON を要求する経路は見つかりませんでした。公開用 place 内のデータ有無と、通常参加・途中参加時の実際の配信順序は未確認です。

**判定 FAIL**