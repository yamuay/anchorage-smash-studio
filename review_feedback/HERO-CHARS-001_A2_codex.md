SHA-256 `38ae0b01dafc70ec6a0648926c48795a78bc134fd8fcecb42299b0bc1928967f`（照合一致） — **FIX-NEEDED**

- **P1-1 — FIXED**。ナカマルの体15点、目2点、目印1点をサーバーと生成スクリプトの両方で照合しています。直下の部品に欠落・重複・未知名があれば、サーバーは複製を破棄して `R.MODEL` の読み込みに進みます。
- **P1-2 — FIXED**。大はにわは種類ごとに部品名を照合し、直下の部品に欠落・重複・未知名があれば旧表示を使います。
- **P2-1 — FIXED**。`build` 時に体の `SurfaceAppearance` がまだ届いていれば新しい体を使い、1点でも未着なら旧表示を使います。

## P0

指摘なし。

## P1

- **`src/server/TownRobotService.luau:193`、`src/server/TownRobotService.luau:218`** — **静的確認済み**。`Robot.Archivable = false` だと `Clone()` が `nil` を返し、次の `copy:GetChildren()` で停止します。今回、複製処理が `pcall` の外に移ったため、例外時も `R.MODEL` に進めません。`Clone()` を `pcall` で保護し、失敗または `nil` なら `cloneHeroLook()` から `nil` を返してください。
- **`src/client/TownGiants.luau:205`、`src/client/TownGiants.luau:323`** — **静的確認済み**。元の部品だけを検査しているため、部品が `Archivable = false` なら複製後の `p.Size` で停止します。`SurfaceAppearance` だけが複製対象外なら画像なしの体を採用します。全点を親なしで複製し、複製後の画像も検査してください。失敗時は作成済みの複製をすべて破棄して旧表示に進む形にできます。

## P2

- **`src/server/TownRobotService.luau:194`、`src/server/TownRobotService.luau:241`、`src/client/TownGiants.luau:202`** — **静的確認済み**。検査は直下だけですが、サーバーはその後すべての子孫を読み、クライアントは部品ごと子孫を複製します。例えば `body__hero` の下に同名の `MeshPart` がもう1点あっても大はにわは検査を通ります。ナカマルでも目印の下に入れた重複部品が採用されます。両方で直下以外の `MeshPart` を拒否し、サーバーの読み込みも検査済みの直下に限定してください。
- **`src/server/TownRobotService.luau:195`、`src/client/TownGiants.luau:205`** — **静的確認済み**。空の `SurfaceAppearance` でも検査を通るため、`ColorMap` が空の見本で旧表示に戻りません。生成スクリプトが設定する `ColorMap` の非空も確認してください。

## P3

指摘なし。

`hero_kit.json` のナカマル18点と大はにわの元部品12点は生成側の一覧と一致し、生成される5種類の大はにわもクライアントの期待名と一致しました。生成スクリプトは両アセットの `MeshPart` の欠落・重複・未知名を検出すると、既存の `HeroLooks` を破棄する前に停止します。`assets/studio/build_hero_looks.luau:31`、`:73`、`:87`

検証は静的レビューのみです。Studio MCP、Local Server 複数クライアント、実機はすべて **NOT RUN** です。