# 役割分担の改訂提案 — 企画・設計は Codex と Grok、実装は Claude（2026-11-22）

> **状態: APPROVED・反映済み（2026-11-22 オーナー Ryota「すべておすすめで Claude に任せます」）。** コミット `6f36a0d`・`3df7290`（ブランチ `chore/team-cycle-ops-002`）と、その後の未コミットの修正（Grok R1 の指摘への対応）。決定: ① Grok には伏せた要約だけ（オーナーの許可があっても範囲は広げない）② まずレビューの段階だけ自動化（`/team-cycle`）③ 新しいブランチ ④ 文書の反映は Claude。凍結仕様（G1/G1b）・HANDOFF 表 D は変えていない。Codex の起動は `codex exec -m gpt-6.2-sol -s read-only --ephemeral -o <file> -`（指示文は標準入力）。Codex の正式なレビューはまだ最後まで完了していない。
>
> **反映時の修正:** `codex exec review` 自体には `--sandbox` が無く、読み取り専用は親の `codex exec -s read-only review ...` で指定する（`--help` で構文の受理だけ確認。実際の効き目は NOT RUN）。
>
> **2026-11-22 15:22 の初回実行で判明:** `codex exec -s read-only --ephemeral review --commit 6f36a0d ... -` は「`--commit` と独自の指示文は併用できない」という引数エラー（終了コード 2）で止まり、レビューは行われなかった（リポジトリの状態は前後で同一）。案 A（プロジェクトの会話経由で伝えられたオーナーの選択）により、`/team-cycle` は review サブコマンドをやめ、`codex exec -s read-only --ephemeral` に指示文（対象の `git show`/`git diff` とプロジェクトのルール）を標準入力で渡す形に変更した。

- **日付 / 起案:** 2026-11-22 / Claude（オーナー Ryota の依頼「企画設計＆レビューを Codex＆Grok、実装を Claude の体制で自動化できますか？」を受けて）
- **Lifecycle gate:** 運用変更（D0〜D5 の担当の入れ替え）。ゲーム機能の変更ではない
- **Feature ID / ブランチ:** 仮の作業 ID `OPS-002`（`feature_list.json` には追加しない）/ 起案は `chore/claude-ops-setup-20261122`、反映は `chore/team-cycle-ops-002`（Git 操作は人間）
- **Status:** APPROVED（反映済み。6f36a0d・3df7290 ＋ 未コミットの修正）

## 1. 背景と課題

- 実際に確かめたこと（2026-11-22 14:58 JST、読み取りのみ）:
  - Codex CLI: Cursor 拡張の中に `codex.exe`（`codex-cli 0.171.0-alpha.13`）がある。`codex exec`（対話なし）と `codex exec review` がある。`~/.codex/auth.json` があり、ログイン済みと見られる。PATH には入っていない。
  - Grok CLI: `~/.grok/bin/grok` がある。`-p/--single` で 1 回だけ質問して答えを受け取れる。`--output-format json`、`--deny`/`--allow`、`--always-approve` がある。
- 今の課題: 設計と実装をどちらも Claude が担当している（HANDOFF「設計の引き継ぎ 2026-11-18 夜」）。同じモデルが設計・実装・自己点検をすると見落としが重なる。Codex のレビューは人間が手で起動しているので待ち時間が出る。
- まだわからないこと: 2 つの CLI を対話なしで動かしたときの実際の動き・使用量・品質。$20 プランで Codex を 1 日に何回動かせるか。

## 2. 役割の現状と提案

| 役割 | 現状 | 提案 |
|---|---|---|
| 企画の批評（遊びの面白さ・子どもに伝わるか・飽きないか） | Grok は任意。Claude が concept brief を書く | **Grok**: 伏せた要約を読んで批評し、2〜3 の代替案を出す（標準の手順に入れる） |
| 実現できるか・工数・凍結仕様との整合 | Codex（コードは変えない） | **Codex**: 同じ。加えて**設計案の下書き**（データの流れ・サーバー権限・RemoteEvent の境界・変更ファイル） |
| S/M/L の 3 案にまとめる | Claude | Claude（Grok と Codex の出力を統合。AI の意見と実際の観察を分けて書く） |
| 案を選ぶ・凍結仕様の改訂 | 人間 | 人間（変わらない） |
| 実装・不具合の修正・Studio と Blender の作業 | Claude | **Claude**（変わらない。`/asset-pipeline` を含む） |
| 独立レビュー | Codex（人間が起動） | **Codex**（Claude が信頼済みの起動スクリプト `scripts/run-codex-review.ps1` で読み取り専用に起動。`review` サブコマンドは使わない。人間の起動も引き続き可）※ 2026-11-22 Codex R2 を受けて更新 |
| commit・push・PR・G4（Play での受け入れ）・マージ・PUBLIC | 人間 | 人間（変わらない） |

**注意（自己レビューの禁止との関係）:** Codex が設計の下書きも担当すると、「設計したモデルがレビューもする」形になる。そこで Codex のレビューでは、設計の下書きを渡さず、新しいセッションで差分と仕様だけを読ませる（今の HANDOFF「レビューは独立させる」の考え方をそのまま使う）。それでも同じモデルなので完全には独立しない。この限界はレビュー記録に書く。

## 3. ファイルごとの変更案（before / after）

> **履歴（HISTORICAL）:** この章は起案時の案。実際に反映した文面は各ファイルが正本で、Codex/Grok の起動のしかた・Grok に渡す範囲はその後の Codex R2/A4 を受けて変わっている（起動スクリプト経由・伏せた要約だけ）。

### 3.1 HANDOFF.md

**(a) 「設計の引き継ぎ」の 1 行目**

before:
```
- **設計も Claude が担当する**。設計図面 `ANCHORAGE-Nagahama_20210803.pdf` を正本に、…
```
after:
```
- **設計の下書きは Codex、企画の批評は Grok、統合と実装は Claude が担当する**（人間の決定 YYYY-MM-DD、`docs/proposals/ROLE_REVISION_2026-11-22.md`）。設計図面 `ANCHORAGE-Nagahama_20210803.pdf` を正本とすることは変えない。…
```

**(b) 「レビューは独立させる」の行**

before:
```
- **レビューは独立させる**（同じモデルが設計と実装を兼ねるため）: 文脈を渡さない別エージェントがコードと設計ノートだけを読み、`review_feedback/latest.json` に書く。
```
after:
```
- **レビューは独立させる**: Codex の新しいセッション（読み取り専用）が、設計の下書きや Claude の説明を渡されずに差分と仕様だけを読み、`review_feedback/latest.json` に書く。Claude は `codex exec review` を起動してよいが、結果を書き換えない。
```

**(c) 編集権限表（A と C の行。B と D は変えない）**

before:
```
| A. 要件定義・設計（**2026-11-18 夜から Claude**。Cursor は任意） | Claude / Cursor Agent | `docs/**`・`harness/**`・`HANDOFF.md`・`feature_list.json`（v0 作成・id 追加のみ）・Obsidian `要件_設計/` | `src/**`・Studio の rbxl・Publish |
| C. レビュー（**独立エージェント**。Cursor は任意で追加） | 独立サブエージェント / Cursor Agent | `review_feedback/`・`docs/REVIEW_*.md`・仕様の追記提案・`feature_list.json` の id 追加のみ | **`passes: true` を書かない**・`src` の大規模修正（typo 1 行以内のみ例外） |
```
after:
```
| A. 企画・設計（**YYYY-MM-DD から: 批評 Grok・設計の下書き Codex・統合 Claude**） | Grok（伏せた要約のみ）/ Codex（読み取り専用）/ Claude | Grok・Codex は出力を返すだけ（ファイルは書かない）。Claude が `docs/**`・`harness/**`・`feature_list.json`（id 追加のみ）に反映 | `src/**`・Studio の rbxl・Publish・凍結仕様 |
| C. レビュー（**Codex の独立セッション**） | Codex（`--sandbox read-only`）/ 人間が起動する Codex | 出力のみ。`review_feedback/`・`docs/REVIEW_*.md` への保存は Claude が原文のまま行う | **`passes: true` を書かない**・`src` を変更しない |
```

**(d) 表 D（承認・公開）は変えない。**

### 3.2 AGENTS.md「Separation of duties」

before:
```
- Codex reviews PR diffs as an independent agent and documents specific actionable findings; it does not approve its own implementation.
```
after:
```
- Codex drafts designs and checks feasibility before implementation, and reviews PR diffs in a fresh read-only session that is not given its own design draft or Claude's reasoning. It documents specific actionable findings; it does not approve its own implementation or design, and it never edits files.
- Grok critiques sanitized concept summaries only (no private source code, secrets or child data unless the owner explicitly authorizes otherwise).
```
（Claude が実装し、人間が commit/push/PR を行う 1 行目は変えない。18 行目の「Claude documents a small/medium/ambitious design comparison … Grok may critique … Codex evaluates technical feasibility」は「Grok critiques, Codex drafts the design and feasibility, Claude consolidates the three options」に変える。）

### 3.3 CLAUDE.md「Roles」

before:
```
- Claude (Cursor Claude plugin): primary designer/implementer and defect fixer. …
- Codex (Cursor plugin / GitHub review): independent review. …
- Grok: optional creative critic for new gameplay concepts, … not a required CI gate or implementation owner. …
```
after:
```
- Claude (Claude Code / Cursor Claude plugin): implementer, defect fixer, Studio and Blender MCP operator, and consolidator of the three options. Prepare feature branch/PR content, but **human performs git commit/push and PR publication under existing HANDOFF.md table D** until that authority is formally revised.
- Codex (CLI `codex exec`, Cursor plugin, GitHub review): design draft and feasibility before implementation; independent review of the actual diff in a fresh read-only session. Never edits implementation files.
- Grok (CLI `grok -p`): standard creative critic for concepts, fun/retention hypotheses and child-friendly UX, using owner-approved sanitized summaries only. Not an implementation owner. Never send secrets, child data or private repository contents without authorization.
```
「Game ideation and improvement」の「Seek independent creative critique from Grok **when the owner opts in**」は「Run the Grok critique by default (`/team-cycle`), unless the owner skips it」に変える。

### 3.4 docs/AI_TEAM_WORKFLOW.md（担当の表）

before:
```
| Game concept and UX hypotheses | Claude + optional Grok | concept brief, three options, fun hypotheses, safety | owner selects proposal; no frozen-spec changes |
| Feasibility and effort check | Codex | technical risks, approximate effort, existing code impacts | no code changes |
| Optional creative critique | Grok | de-identified synopsis, UX proposals | only for large feature/retention milestones |
```
after:
```
| Concept critique | Grok (sanitized summary) | confusion/boredom risks, 2–3 alternatives, labelled as hypotheses | no code or private data sent |
| Feasibility and design draft | Codex (read-only) | technical risks, effort, design draft, frozen-spec conflicts | no code changes |
| Three options (S/M/L) | Claude | consolidated options, fun hypothesis, KPI, playtest | owner selects proposal; no frozen-spec changes |
```
「Agent concurrency」の段落に「`/team-cycle` は Grok → Codex → Claude を 1 つずつ順に動かす（同時に 2 つまでのルールを守る）」を足す。「Automation boundary」の「Start with manual PR-based handoff」は「`/team-cycle` による CLI 経由の受け渡しを使ってよい（人間の停止点は残す）」に変える。

## 4. `/team-cycle <ID>` の流れ（起案時の案）

> **履歴（HISTORICAL）:** 現在の手順は `.claude/commands/team-cycle.md` が正本。下の表の `codex exec ...` の直接起動や `review` サブコマンドは使わない。

| # | 担当 | やること | 出力 | 止まる条件 |
|---|---|---|---|---|
| 0 | Claude | 事前確認: ブランチが main でない・ID が 1 つ・作業ツリーの状態・CLI の有無と使用量 | 事前確認の記録 | どれか満たさない → NOT RUN で止まる |
| 1 | Claude → Grok | 伏せた要約（下の 5.3）を作り、`grok -p` で批評を受ける | 批評（混乱・退屈の危険、代替案 2〜3。仮説と明記） | Grok が使えない → Claude が代替案を出し、「独立した批評ではない」と書く |
| 2 | Claude → Codex | 要約と仕様の該当部分を渡し、`codex exec --sandbox read-only` で実現性と設計の下書きを受ける | 技術的な危険・工数・設計の下書き・凍結仕様との衝突 | G1/G1b と衝突 → ここで止めてオーナーに報告 |
| 3 | Claude | 1 と 2 を統合して S/M/L の 3 案にする | 3 案（面白さの仮説・範囲・危険・KPI・子どもでの確かめ方） | — |
| ⏸ A | **人間** | 案を選ぶ（凍結仕様の改訂が要るなら正式な手続き） | 選んだ案 | 返事があるまで進まない |
| 4 | Claude | 実装・`rojo build`・`test_guard.py`・対応する Studio MCP の確認 | 差分・ビルドの結果・PASS/FAIL/NOT RUN | ビルド FAIL → 直すまで次へ進まない |
| 5 | Claude → Codex | `codex exec -m gpt-6.2-sol -s read-only --ephemeral -o <file> -`（指示文は標準入力。`review` サブコマンドは `--commit` と指示文を併用できないので使わない。新しいセッション。設計の下書きと Claude の説明は渡さない）→ 結果を原文のまま `review_feedback/` に保存 → Claude が直す → もう一度レビュー | レビューの記録・修正の差分 | **最大 3 回**。3 回目でも重大な指摘が残る → 止めてオーナーに報告 |
| ⏸ B | **人間** | commit・push・PR・Local Server 2〜4 人・スマホ実機・G4・マージ | — | 人間の作業 |

`passes:true`・自動マージ・PUBLIC・課金や広告の有効化は、どの段階でも行わない。

## 5. 安全の設計

> **履歴（HISTORICAL）:** 現在の安全策は `.claude/README.md`・`docs/ENV_SETUP.md` が正本（git/gh の読み取り許可リスト、Codex/Grok は起動スクリプト経由のみ、guard は柵であって安全の境界ではない）。

1. **Codex は読み取り専用。** 必ず `--sandbox read-only` を付けて起動する。Codex にはファイルを書かせない（レビュー結果の保存は Claude が原文のまま行う）。
2. **Grok は書き込みと承認なしの実行をオフにする。** `--always-approve` は使わない。`-p` の 1 回の質問だけにし、`--deny` でファイル書き込み・シェルを止める。リポジトリのフォルダでは起動しない（空の作業用フォルダで起動する）。
3. **Grok に渡すのは伏せた要約だけ**（オーナーが決めるまでの既定値）。ゲームの仕組み・対象年齢・悩んでいる点を短い文章で渡す。ソースコード・リポジトリのファイル・秘密情報・子どもや保護者のデータ・未公開の placeId などは渡さない。渡した文章はそのまま記録に残す。
4. **Claude の hook は Codex と Grok には効かない。** `guard.py` は Claude の Bash/PowerShell/Edit だけを見ている。そこで 1 と 2 を Claude 側のコマンドの書き方で守り、hook には「`codex` を `--sandbox read-only` なしで起動する」「`grok` を `--always-approve` 付きで起動する」を拒否するルールを足す案にする（`test_guard.py` にテストを追加）。
5. **同時に動く AI は 2 つまで。** Grok → Codex → Claude を 1 つずつ順に動かす。
6. **使用量の上限（$20 の Codex プラン）。** 1 つの ID につき Codex は設計 1 回とレビュー最大 3 回、合わせて 4 回まで。動かす前に使用量を確かめ、残りが少なければ止めて人間に知らせる。有料 API・API キーは使わない。定期実行・常駐ループにはしない（コマンドを人が起動したときだけ動く）。
7. **凍結仕様（G1/G1b）は変えない。** 衝突が見つかったら手順 2 で止める。

## 6. オーナーに決めてほしいこと

1. **Grok に渡す範囲:** 要約だけ（既定・おすすめ）か、コードの一部も渡すか。コードを渡す場合は、範囲（例: `src/shared/Config.luau` だけ）と xAI に送ることへの許可が要る。
2. **始め方:** 手順 5（レビューの自動化）だけで始めるか（おすすめ。リスクが低く、効果がすぐわかる）、手順 0〜5 を全部作るか。
3. **ブランチ:** 今の `chore/claude-ops-setup-20261122`（.claude の整備と同じテーマ。ただし OPS-001 の再レビュー中なので差分が混ざる）か、新しいブランチ（例: `chore/team-cycle-ops-002`。おすすめ）か。
4. **反映のしかた:** 上の 3 の変更案を、オーナーが自分で反映するか、Claude に反映させるか（反映するときは、承認の記録を HANDOFF に残す）。

## 7. 測るもの（試しに使う期間）

| 指標 | 出どころ | 計算 | 基準の期間 | 目標（案） | ガードレール | 結果 |
|---|---|---|---|---|---|---|
| レビュー待ちの時間 | PR とレビュー記録の時刻 | 実装の終わり → レビュー結果まで | unavailable | 今より短くなる | レビューを飛ばした ID が 0 | NOT MEASURED |
| 人の Play で見つかった不具合 | progress.md・レビュー記録 | Play で見つかった件数 / ID | unavailable | 減る | 重大な見落としが 0 | NOT MEASURED |
| Codex の使用量 | `codex` の使用量表示 | 1 ID あたりの回数 | unavailable | 4 回以下 | 月の上限に届かない | NOT MEASURED |

試す範囲: 小さな承認済みの ID 1〜2 件。期間は 2 週間ほど。

## 8. 実施状況（2026-11-22 16:20 JST 時点で更新）

- 済み: 役割の文書への反映（6f36a0d）、`/team-cycle`（レビュー段階のみ）、guard の codex/grok ルールとテスト（6f36a0d・3df7290 と未コミットの修正）、Codex R1 の起動（1 回目は引数エラー、2 回目は使用量上限で途中終了・`review_feedback/OPS-002_R1_codex_raw.log`）、Grok による代替の批評（`review_feedback/OPS-002_R1_grok.md`・Codex のレビューではない）と、その指摘 1〜15 の修正。
- 以下は当初の NOT RUN 一覧（起案時点）。上の「済み」に入ったもの以外は今も NOT RUN。

- `codex exec` / `codex exec review` の実行（一度も動かしていない。動き・品質・使用量は不明）
- `grok -p` の実行（同上）
- `/team-cycle` コマンドの作成（この文書は提案だけ）
- hook への codex/grok 用のルール追加と `test_guard.py` への追加
- HANDOFF.md・AGENTS.md・CLAUDE.md・docs/AI_TEAM_WORKFLOW.md への反映（オーナーの承認後）
- Codex による、この提案そのものの独立レビュー
- Git の操作（commit・push はしていない）

No auto-merge, PUBLIC or feature passes without existing human approval. See `docs/END_TO_END_GAME_LIFECYCLE.md`.
