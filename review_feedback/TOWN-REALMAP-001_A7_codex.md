850555b634f81a5e05d6a7273d278753848eda9251b7b7e109046642be7fc9d5

**P1｜`src/shared/RealTraffic.luau:30`、`C:/tmp/plateau-real/review/A7.patch:322` — 座標変換に必要な定数がパッチから欠落**

- **問題**　指定コミットに A7 を適用すると、`RealTraffic.read()` が使う `M`、`EAST`、`NORTH` の宣言が消えます。正常な交通データでも、最初の道路または線路の座標変換で算術エラーになります。途中参加者も同じ処理を通ります。
- **再現**　`ENABLED=true` で正常な街と道路データを用意し、`TrafficOrigin` 設定後に `RealTraffic.read()` を呼びます。サーバー側は `pcall` 内で失敗し、クライアント側は `build()` に到達しません。
- **修正**　基準コミットの単位換算と原点オフセットの宣言を残してパッチを再生成してください。
- **確認済み**　指定コミットと A7 の差分で確認。作業ツリーには両宣言が残っており、指定パッチと一致しません。

**P1｜`src/server/RealCity.luau:442`、`src/shared/RealTraffic.luau:33` — 壊れた経路でも実寸の街が有効になる**

- **問題**　サーバーは `roads` と `rails` がテーブルであることだけを確認します。各経路の検証前に実寸の街を採用するため、読み取り時に失敗しても旧市街へ戻れません。
- **再現**　ほかの値を正常に保ち、`Traffic.Value` を `{"roads":[{}],"rails":[]}` にします。検査を通過し、`RealTraffic.read()` の `#v` で `road.loop` が `nil` のため失敗します。
- **修正**　街の採用前にサーバーで道路・線路の必須項目、座標列の長さと数値型、時刻表と線路の対応を検証し、失敗時は配信前に旧市街へ戻してください。
- **確認済み**　静的に分岐と失敗箇所を確認しました。

**P2｜`src/server/RealCity.luau:424`、`src/server/RealCity.luau:446` — 読み込み失敗時に実寸の街が残る**

- **問題**　組み立て済みの `Workspace.Fukuoka` がある状態で `Places` または `Traffic` が欠けると、`build()` はそのモデルを残して `nil` を返します。旧市街の生成後も実寸の街が残ります。
- **再現**　`Workspace.Fukuoka` を保存した place で `ENABLED=true` にし、`Places` を欠いた状態で起動します。
- **修正**　旧市街への切り替え時に、組み立て済みの実寸モデルを `ServerStorage` に退避する処理を失敗経路で共通化してください。
- **確認済み**　早期リターン時にモデルが残ることをコードで確認しました。画面上の重なり方は未確認です。

**P2｜`src/shared/RealTraffic.luau:26`、`src/client/TownTraffic.luau:775` — 配信が30秒を超えると乗り物が復旧しない**

- **問題**　`WaitForChild` のタイムアウト後に `nil.Value` を参照します。クライアントは `TrafficOrigin` と `TrafficMode` の変更だけを監視しているため、その後データが届いても再読み込みされません。
- **再現**　途中参加時に属性が先に届き、`RealTrafficLayout` の到着が30秒を超え、その後モードが変わらない場合に発生します。
- **修正**　タイムアウトを処理し、データ到着時にも現在の属性を再確認して描画を再試行してください。
- **仮定**　この配信遅延は実機未検証です。タイムアウト後の処理と再試行条件はコードで確認しました。

指定範囲の車両・列車経路、名所座標、ジム扉座標について、`src` に残った実データや、通常の `ENABLED=false` 経路から削除済みファイルを要求する箇所は見つかりませんでした。ただし、`ServerStorage.RealCity` を含む place をそのまま公開すると、無効時も `Places` と `Traffic` は公開版のサーバー側に残ります。公開用 place の内容は未確認です。

`RealLandmarks.LIST/get/at` の参照は `RealCity` と `RankService` にあります。`RankService` の条件は設定値の `RealCity.enabled()` で、読み込み成功を保証しません。`RealCity.build()` が失敗した場合も `get()` を呼び得ます。初期状態の空リストでは `nil` を返します。

静的レビュー **FAIL**。Studio MCP、Local Server 複数クライアント、実機はすべて **NOT RUN**。

**判定 FAIL**