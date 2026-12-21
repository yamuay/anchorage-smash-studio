# 当てはめの例 — ANCHORAGE SMASH STUDIO（Roblox）

> [汎用版のルール](HARNESS_RULES.md) を、このプロジェクトではどう埋めているか。ほかのプロジェクトでは、この表の右の列を自分のものに差し替える。
> ここにあるのは 2026-11-29 時点の内容（体制の行は 11-29 に追加）。正本は各ファイル（`CLAUDE.md`、`AGENTS.md`、`HANDOFF.md`、`.claude/`）。

## 差し替える箇所と、このプロジェクトの値

| 汎用版の項目 | このプロジェクトの値 | 書いてある場所 |
|---|---|---|
| 実装役 | Claude（Claude Code）。Roblox Studio と Blender の MCP の操作も担当 | `CLAUDE.md` Roles |
| レビュー役 | Codex（`gpt-6.2-sol`、レビューのときだけ reasoning effort `medium`）。PR では `@codex review` | `CLAUDE.md`、`scripts/run-codex-review.ps1` |
| 批評役 | Grok。伏せた要約だけ | `scripts/run-grok-critique.ps1` |
| 承認・人の確認 | 持ち主（Ryota）。ゴールを決める、Studio の Play とスマホの実機で確かめる、Creator Hub での作業（バッジ・日本語の名前・公開） | `HANDOFF.md` 編集権限表 D |
| 進行 | コーディネーター（プロジェクトのチャットで持ち主と話す Claude）。スレッドを立て、結果と決めてほしいことを届ける | プロジェクトのしくみ |
| 実装のモデル | Claude Opus（持ち主の決定 2026-11-25）。スレッドごとに 1 つの仕事を PR まで | プロジェクトのメモリ |
| Codex が上限のとき | Grok が講評を代わる（持ち主の希望）。ただし Grok は伏せた要約しか読まないので、**差分のレビューの代わりにはならない**（`CLAUDE.md` Roles）。Codex のレビューは NOT RUN として残し、上限が戻ってから受ける | プロジェクトのメモリ、`CLAUDE.md` |
| 同時に動かす AI | 最大 2 体 | `AGENTS.md` |
| 保護ブランチ | `main`・`master` | `.claude/hooks/guard.py` |
| 凍結ファイル | `docs/SPEC.md`（G1／G1b で凍結した仕様。試合 180 秒・ストック 3 など） | `.claude/settings.json` deny、guard |
| 受け入れフラグ | `feature_list.json` の `passes`。人が Studio で Play して確かめたあとにだけ立てる。2026-12-22 から公開の関門は版ごとの受け入れ（`STUDIO_ORG.md` 5 章）で、`passes` は機能ごとの印として残す | guard（編集をメモリ上で当てて、`true` に変わる項目があれば止める） |
| 直接起動させない CLI | `codex`・`grok`。起動スクリプト（モデル・読み取り専用・作業フォルダ・環境変数を固定）からだけ起動 | guard、`scripts/run-*.ps1` |
| ビルド | `rojo build`（Rojo 7.7.1） | `.github/workflows/ci.yml` |
| CI | guard のテスト、MCP 設定の整合、画面の文言の漢字チェック、起動スクリプトのテスト、`rojo build`。Windows ランナー（開発 PC と同じ OS） | `.github/workflows/ci.yml` |
| 人による受け入れ | Studio の Local Server で 2〜4 人、スマホの実機。CI では確かめられないので NOT RUN と書いて人に頼む | PR テンプレート |
| MCP の許可 | Roblox Studio・Blender・clusterControl のすべての道具を allow（持ち主の決定 2026-11-23。許可の画面で判断できないため）。そのかわり、アップロードと公開は会話で先に確認する | `.claude/settings.json`、`.claude/README.md` |
| マージ | マージ専用のクラウドのスレッド。CI 成功 → `@codex review` 1 回 → 新しい P0・P1 が無ければマージ。持ち主の言葉「自動でマージしてよいです」（2026-11-23） | プロジェクトのメモリ |
| ブランチ保護 | 使えない（非公開リポジトリ・無料プラン）。guard とマージの手順で補う。GitHub Pro にするとき、または公開するときに見直す | プロジェクトのメモリ |
| コミットと PR の言語 | 日本語で、くわしく | プロジェクトの指示 |
| 迷ったときの決め方 | 「小学 5 年生ならこうする」と推測して決め、止まらずに進める。ただし新しい大きな機能（小・中・大の 3 案を出す大きさ）と凍結仕様の変更は、持ち主の承認を受けてから作る（`AGENTS.md` の Creative iteration gate）（持ち主 2026-11-28「決めてほしいことはすべて小学5年生だったらこうするだろうを推測して進めて」） | プロジェクトのメモリ |
| 上限で止まったとき | リセットの時刻に再開する（持ち主 2026-11-28） | プロジェクトのメモリ |
| クラウドと PC の分け方 | クラウドのスレッド: リポジトリでの設計・コード。PC のスレッド（Remote Control）: Roblox Studio・Blender・Rojo・録画。PC は 1 スレッドずつ、コーディネーターが受けわたす | プロジェクトのメモリ |
| ブラッシュアップのプロンプト | [BRUSHUP_PROMPT.md](BRUSHUP_PROMPT.md)。街の見た目を素材から磨くときは [MINIATURE_PROMPT.md](MINIATURE_PROMPT.md)（2026-11-30） | この文書の一覧 |
| 作業フォルダの共有 | PC の 2 つのスレッドが 1 つの作業フォルダを共有。ブランチ操作の前に `git status` | guard（未コミットの変更があると、既存ブランチへの切り替えを止める） |

## Roblox に固有の「止める場所」

汎用版の「取り消しにくい外部への操作」は、このプロジェクトでは次のもの。

- **Roblox へのアップロード**（メッシュ・画像。Open Cloud）。アップロードした素材は審査に出て、ID が残る。実行の前に確認する。
- **`save_place`（プレースの保存）と Publish。** Studio からの保存は、遊べる版にそのまま入る。
- **PUBLIC にすること・年齢の設定・課金・広告。** 持ち主だけが操作する。
- **保存データを書き込む Play。** Studio の Play も本番と同じ保存先に書く。Play の前に、保存先とテスト用のアカウントを確かめる（`docs/PUBLISH_CHECKLIST.md`）。確かめられなければ実行せず、NOT RUN と理由を書く。
- **名前の決まり（オーナー 2026-11-25 18:57 JST）**: 体験名とプレース名は **`ANCHORAGE SMASH STUDIO`**（番号なし）。保存のあとに名前を書きかえない。版（バージョン）とリビジョンの番号は名前に出さず、`docs/PLACE_VERSIONS.md` で管理する（`save_place` のたびに 1 行足す）。体験名は、ルートのプレース名と同じになる（別々の名前にはできない。2026-11-25 に確認）。日本語のページの名前は Roblox の翻訳が元の名前に合わせて作る（少し遅れて変わる）。名前が変わっていたら、プレース名を Open Cloud で `ANCHORAGE SMASH STUDIO` に戻す。

## Roblox に固有の「確かめかた」

- Studio MCP でできるのは、道具が対応している 1 人での確認（出現・攻撃・試合・結果）と、ログ・画面の取得まで。**人が遊ぶことの代わりにはならない。** 2 人以上の試合とスマホの実機は、実際にやるまで NOT RUN。
- 画面の文言は、小学 5 年までに習う漢字は漢字で、それより上はひらがなで書く。`scripts/check-kids-kanji.py` が CI で確かめる。これは「利用者に合わせた決まりを、スクリプトで確かめる」例で、ほかのプロジェクトでは、用語の統一や禁止語のチェックに当たる。
- 子ども向けの安全（自由チャットなし・課金なし・外部リンクなし・個人を特定できる記録なし）は `docs/SAFETY_MATRIX.md` と、プロジェクトのスキル（`.claude/skills/`）で毎回確かめる。

## スマホ表示で確かめる

持ち主の依頼（2026-11-29）: **これからの画面の確認は、毎回スマホ表示でもする。** 画面・カメラ・動き・光など、見た目が変わる PR はすべて対象（サーバーだけの変更や文書だけの変更は「対象外」と理由を書く）。

1. Play の前に、Studio のデバイスエミュレーターを Edit で切りかえる（`StudioDeviceSimulatorService`。Studio のスキル `rbx-device-simulator-lua`）。**先に `SetDeviceAsync`、そのあとで `SetOrientationAsync`**（端末をえらぶ前に向きを変えるとエラーになる）。
2. **小さい Android（Samsung Galaxy A06）と iPhone（iPhone 16）の横向き**で Play する。ゲームは横向きだけ（`StarterGui.ScreenOrientation = LandscapeSensor`）なので、縦向きは大きく崩れないかだけ見る。iPad と PC 表示でも、前と変わっていないかを見る。
3. 変えた画面に加えて、ジムを歩く画面と練習中の画面を撮る。見る所:
   - 戦う 2 人とリングが、ボタン・板・文字でかくれていない。キャラが小さすぎない
   - 移動（左下）・ジャンプ（右下）・技のボタンが重ならない。画面の外に出ない
   - 「通報」がいつでも 1 回で押せる
   - 変えたボタンを実際に押して動く
4. 終わったら Play を止めて `StopSimulationAsync` で元の表示にもどす。
5. PR の表に、端末名・画面の大きさ・PASS / FAIL / NOT RUN を書く。**エミュレーターの確認は、スマホ実機の確認の代わりにならない**（重さ・指での押しやすさ・持ちにくさは実機だけ）。実機は別の行に書く。

道具のくせ（2026-11-29 に確認）: エミュレーターでは、マウス入力の x は `AbsolutePosition.X` に左の安全な余白（iPhone 16 は 59・A06 は 47）を足した値、y は `AbsolutePosition.Y` のまま。`UserInputService.InputBegan` の位置で確かめられる。`execute_luau` の実行中に試合が始まると、道具がカメラの種類を元にもどしてしまうので、試合の開始をまたいで待たない。

## このプロジェクトにあって、テンプレートに入れていないもの

必要になったら、このリポジトリから写して使う。

| もの | 場所 | 使いどころ |
|---|---|---|
| Codex・Grok の起動スクリプト（Windows・PowerShell） | `scripts/run-codex-review.ps1`、`scripts/run-grok-critique.ps1`、`scripts/launcher-common.ps1` | PC の上で、Claude からほかの AI の CLI を起動するとき。PR の `@codex review` だけで足りるなら要らない |
| レビューの繰り返しの手順（最大 9 回・Codex の呼び出しは 10 回まで（2026-12-21 オーナーが 3 回・4 回から上げた）） | `.claude/commands/team-cycle.md` | レビューを PC の上で自動で回すとき |
| 作業の開始・PR の作成のコマンド | `.claude/commands/start-feature.md`、`pr-draft.md` | 手順をスラッシュコマンドにしたいとき |
| 企画の段階の進め方（市場調査・S／M／L の 3 案・公開後の PDCA） | `docs/AI_TEAM_WORKFLOW.md`、`docs/MARKET_RESEARCH_PLAYBOOK.md`、`docs/POST_RELEASE_PDCA.md` | 利用者向けの製品を作るとき |
| セッションの引き継ぎの書式 | `harness/SESSION_HANDOFF_TEMPLATE.md` | AI から AI、AI から人へ作業を渡すとき |
| MCP の設定の整合チェック | `scripts/check-mcp-sync.py` | 複数の AI に同じ MCP を使わせるとき |

## ここまでに学んだこと（ほかのプロジェクトでも起きること）

- **文字を読むだけの guard は、何度レビューしても抜け道が見つかる。** 3 回の Codex レビューで毎回見つかった。だから「柵」と割り切り、deny・ブランチ保護・人の確認を重ねる。拒否の一覧ではなく、**許可の一覧**（allowlist）にしたら安定した。
- **権限は、小さく始めて、持ち主の言葉で 1 段ずつ広げた。** 最初は Claude の git の書き込みをすべて止めた（2026-11-22 朝）→ コミット・プッシュ・PR まで（同日）→ fetch・切り替え・取り込み（11-23）→ 自動マージは専用のスレッドに（11-23）。広げるたびに、guard とテストと文書を同じ PR で直した。
- **レビュー役の利用量には上限がある。** マージの直前に 1 回だけ頼む形にしたら、回るようになった。
- **「進めてください」はマージの許可ではなかった。** あいまいな返事は聞き直す。持ち主が「自動でマージしてよい」と言ってから、自動にした。
- **作業フォルダを共有すると、未コミットの変更がほかのブランチに付いてくる。** guard で切り替えを止め、`git status` を先に見る決まりにした。
