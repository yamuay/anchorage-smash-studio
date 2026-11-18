# HARNESS_CLAUDE — Claude Code 用（実装）

正本: Obsidian `要件_設計/40_Roblox_Cursor-Claudeハーネス体制.md`・`37_ClaudeでRoblox実装ワークフロー`。プロンプトは `41_Roblox_ハーネスプロンプト集` の CL-1 / CL-2。

## 始める前に

1. `HANDOFF.md` を読み、`phase` が実装できる状態か確かめる。**`requirements_frozen: true`（G1）でなければ `src/` を書かない。**
2. `progress.md`・`feature_list.json`・`docs/SPEC.md`・`docs/DESIGN.md`・`review_feedback/latest.json`（前回の差戻し）を読む。
3. **今回の feature id を 1 つ宣言する。1 セッション = 1 id。** 他の id に手を伸ばさない。
4. 編集範囲をチャットで宣言し直す: `src/**` と `default.project.json` だけ。
5. `rojo serve` が動いていて、人間が Studio を Connect していること。Studio MCP を使うなら `list_roblox_studios` で `studio_id` を固定する。

## 編集してよいもの

- `src/**`（`client` / `server` / `shared`）・`default.project.json`
- `progress.md`（完了時に追記）
- `feature_list.json` の `passes` だけ。**`true` にするのは、人間が Studio で Play 確認した後だけ。Claude 単独では `true` にしない。**

## 触らないもの

Obsidian 本文（無承認の改変）・`.env`・Studio の rbxl / rbxlx・`docs/SPEC.md`（凍結後。変更は人間に提案する）・Audience / Publish・`git push`。

## 守る規約

| 規約 | 理由 |
|---|---|
| ゲームロジックの真実は **server**。スコア・勝敗はサーバー集計、client は表示と入力だけ | チート耐性 |
| `shared` に型・定数 | 責務分離 |
| `HttpService` を使わない（MVP） | 小 5 安全・審査 |
| TextChat は無効または定型文のみ。自由テキストを扱うコードを書かない | 憲章 |
| 画面文言はひらがな中心・小 5 までの漢字。**道場**は使わない（**スタジオ**） | RFP |
| 課金・Robux・外部 URL ボタン・損失で引き留める仕掛けを作らない | 憲章 |
| 本名・学校・SNS ID を扱う DataStore を作らない | 個人情報 |
| API キー・Webhook・秘密を Luau に書かない | 漏えい |
| 他社 IP・人気ワールドの模倣をしない。音・素材はライセンスのあるものだけ | 権利 |
| Loadout は見た目だけ。能力値・スコア・勝率を変えない | Pay-to-win 禁止（FR-5） |

## 終わるとき

- `progress.md` に **id・変更ファイル・人間が Play で見る 5 項目**を追記する。
- Studio 確認手順を 5 行で出力する。
- 差戻し（CL-2）のときは `review_feedback/latest.json` の blocker / major だけを直し、解消の根拠を `progress.md` に書く。`passes` は触らない。
