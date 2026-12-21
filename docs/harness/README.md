# 開発ハーネス — ほかのプロジェクトでも使うためのルールとテンプレート

ANCHORAGE SMASH STUDIO で回している開発の進め方（複数の AI と 1 人の持ち主）を、ほかのリポジトリでも使えるようにまとめたもの。

| ファイル | 中身 |
|---|---|
| [HARNESS_RULES.md](HARNESS_RULES.md) | **汎用版のルール。** 役割分担、Git の権限、作業の流れ、レビューとマージ、止める場所、記録の決まり、止まらずに進める決まり、クラウドと PC の分け方。プロジェクトに依存しない |
| [STUDIO_ORG.md](STUDIO_ORG.md) | **スタジオ体制。** 大手ゲーム会社の役（プロデューサー・ディレクター・QA 班）と 6 つの段の関門を、1 人と複数の AI に当てはめたもの。HARNESS_RULES に重ねて使う |
| [EXAMPLE_ROBLOX.md](EXAMPLE_ROBLOX.md) | **当てはめの例。** このプロジェクト（Roblox）で、汎用版の【差し替え】をどう埋めているか。Roblox に固有の決まりはここ |
| [BRUSHUP_PROMPT.md](BRUSHUP_PROMPT.md) | **このプロジェクトを続けて磨くときに AI に渡すプロンプト。** コピーしてそのまま使える。ほかのプロジェクト用のひな形は `templates/BRUSHUP_PROMPT.template.md` |
| [MINIATURE_PROMPT.md](MINIATURE_PROMPT.md) | **福岡の街のジオラマを「本物のミニチュア」に見えるまで、素材から磨くときのプロンプト。** 目標の見え方（10 のしるし）・見本の台・素材の棚・点数のつけ方・止まる所。体制は BRUSHUP_PROMPT と同じ |
| [templates/](templates/) | **ほかのリポジトリにそのまま入れるテンプレート一式**（下の表） |
| [install.py](install.py) | テンプレートを別のリポジトリに写すスクリプト |

## テンプレートの中身

| テンプレート | 入れる先 | 役目 |
|---|---|---|
| `templates/CLAUDE.template.md` | `CLAUDE.md` | Claude への指示（役割・流れ・止める場所・記録の決まり） |
| `templates/AGENTS.template.md` | `AGENTS.md` | すべての AI に共通のルール（Codex などが読む） |
| `templates/MERGE_PROCEDURE.template.md` | `docs/MERGE_PROCEDURE.md` | マージの手順書（CI → レビュー 1 回 → P0・P1 が無ければマージ） |
| `templates/dot-claude/settings.json` | `.claude/settings.json` | 許可（allow）と禁止（deny）、フックの登録 |
| `templates/dot-claude/hooks/guard.py` | `.claude/hooks/guard.py` | 止めたい操作を実際に止めるフック。**書き換えずに使う** |
| `templates/dot-claude/hooks/guard_config.json` | `.claude/hooks/guard_config.json` | guard の設定。**プロジェクトごとに書き換えるのはここ** |
| `templates/dot-claude/hooks/test_guard.py` | `.claude/hooks/test_guard.py` | guard のテスト（457 件）。CI でも回す |
| `templates/dot-claude/hooks/session_start.py` | `.claude/hooks/session_start.py` | セッションの最初に、ブランチと未コミットの数、守るルールを表示する |
| `templates/dot-github/workflows/ci.yml` | `.github/workflows/ci.yml` | CI（guard のテスト ＋ ビルドの置き場所） |
| `templates/dot-github/pull_request_template.md` | `.github/pull_request_template.md` | PR の本文の書式（PASS / FAIL / NOT RUN の表） |
| `templates/BRUSHUP_PROMPT.template.md` | `docs/BRUSHUP_PROMPT.md` | 続けて磨くときに AI に渡すプロンプトのひな形（`<...>` を埋めて使う） |
| `STUDIO_ORG.md` | `docs/STUDIO_ORG.md` | 役と 6 つの段の関門（そのまま写す。担当と上限の数を書き換える） |
| `templates/DIRECTION.template.md` | `docs/DIRECTION.md` | ゲーム（製品）の芯 3〜5 本と、作らないもの。ディレクター役の基準。持ち主が承認する |
| `templates/GREENLIGHT.template.md` | `docs/templates/GREENLIGHT.md` | 企画書 1 枚（段 1）。ねらう数字と、やめる条件を先に書く |
| `templates/POSTMORTEM.template.md` | `docs/templates/POSTMORTEM.md` | 公開 7 日後のふり返り 1 枚（段 6） |
| `templates/QA_SCRIPT.template.md` | `qa/regression/TEMPLATE.md` | 確認の台本（1 項目 1 ファイル） |
| `templates/progress.template.md` | `progress.md` | セッションの記録の書式 |
| `templates/feature_list.template.json` | `feature_list.json` | 作業 ID の一覧と、受け入れフラグ（`passes`） |

テンプレートのフォルダ名を `dot-claude`・`dot-github`、ファイル名を `*.template.md` にしているのは、このリポジトリの中で Claude Code や GitHub が本物の設定として読み込まないようにするため。

## 新しいリポジトリへの入れ方

必要なもの: Python 3.9 以上、git。PR まで AI に任せるなら GitHub CLI（`gh`）。

1. **写す。** このリポジトリの直下で実行する。すでにあるファイルは上書きしない（`SKIPPED` と表示されるので、手で取り込む）。

   ```
   python docs/harness/install.py <入れる先のリポジトリのパス>
   ```

   Windows では、フックを動かすコマンドが自動で `py -3` になる（Mac・Linux は `python3`）。変えたいときは `--python "python"` のように指定する。

2. **`CLAUDE.md`・`AGENTS.md`・`docs/MERGE_PROCEDURE.md`・`docs/BRUSHUP_PROMPT.md` の `<...>` を埋める。** 決めることの一覧は [HARNESS_RULES.md の 8 章](HARNESS_RULES.md#8-プロジェクトごとに決めること)。

3. **`.claude/hooks/guard_config.json` を書き換える。**

   | キー | 意味 | 例 |
   |---|---|---|
   | `rules_doc` | 止めたときのメッセージに出す、ルールの文書の名前 | `"CLAUDE.md"` |
   | `protected_branches` | 直接さわらせないブランチ | `["main", "master"]` |
   | `remote` | fetch・push を許すリモート | `"origin"` |
   | `frozen_files` | 編集させないファイル（リポジトリの直下からのパス） | `["docs/SPEC.md"]` |
   | `acceptance` | 受け入れフラグの場所。AI が `true` にする編集を止める。要らなければ `null` | `{"file": "feature_list.json", "list_key": "items", "id_key": "id", "flag_key": "passes"}` |
   | `launcher_only_tools` | 直接起動させない CLI と、止めたときに出す案内 | `{"codex": "scripts/run-codex-review.ps1 から起動する"}` |

   設定ファイルが無い・壊れているときは、既定の値（`main`／`master` の保護と、git・gh の許可の一覧）だけで動く。

4. **ビルドとテストを入れる。** `.github/workflows/ci.yml` の「replace me」の手順を差し替え、同じコマンドを `.claude/settings.json` の `allow` に足す（例: `"Bash(npm test:*)"`）。使う MCP の道具もここに足す。

5. **guard のテストを回す。** `ALL PASS` と出れば入っている。

   ```
   python .claude/hooks/test_guard.py
   ```

6. **`.gitignore` に足す。** `.claude/settings.local.json` と `__pycache__/`。

7. **作業ブランチでコミットして、PR にする。** guard は `main` の上での編集を止めるので、入れたあとの作業は、必ず作業ブランチで行う。

8. **GitHub の側。** 使えるプランなら `main` のブランチ保護（PR 必須・直接 push 不可）を入れる。PR で `@codex review` を使うなら、リポジトリに Codex の連携を入れる。

9. **持ち主が決めて、記録する。** 自動でマージしてよいか（`docs/MERGE_PROCEDURE.md` の 0 章）、取り消しにくい外部への操作の一覧（`CLAUDE.md`）。

## guard が止めるもの・止めないもの

止めるもの（`test_guard.py` で確かめている）:

- 保護ブランチ・切り離された HEAD の上での、ファイルの編集
- 保護ブランチの上でのコミット、保護ブランチへの push、force push、`--all`／`--tags`／`--delete` 付きの push
- `git rebase`・`reset`・`tag`・`pull`・`checkout <ブランチ>`・`stash` の書き込み・`config` の書き込み など、許可の一覧に無い git
- `gh pr merge`・`close`・`review`・`gh release`・`gh api` の書き込み など、許可の一覧に無い gh
- 凍結ファイルの編集（Edit／Write と、シェルからの書き込み）
- 受け入れフラグを `true` にする編集
- `bash -c`・`cmd /c`・`powershell -Command` に包んだ上のもの、変数に入れたコマンド名、`eval`、`-EncodedCommand`

止めないもの（文字を読むだけなので、見えない）:

- スクリプトやほかのプログラムの中で実行される git（`python x.py` の中の `git push` など）
- guard や設定ファイルそのものの書き換え

だから guard は「うっかり」を止める柵として使い、`settings.json` の deny、GitHub のブランチ保護、人またはマージの手順による確認を重ねる。`.claude/` を変える PR は必ずレビューを通す。guard 自身が壊れたときは、セッションを止めないように、通す側に倒れる。

## 元になった仕組み（このリポジトリ）

`CLAUDE.md`、`AGENTS.md`、`HANDOFF.md`（編集権限表）、`.claude/settings.json`、`.claude/hooks/guard.py`、`.claude/README.md`、`docs/AI_TEAM_WORKFLOW.md`、`docs/PUBLISH_CHECKLIST.md`、`.github/workflows/ci.yml`、`progress.md`、`feature_list.json`。テンプレートの guard は、このリポジトリの guard の判定をそのまま使い、プロジェクトに固有の値（凍結ファイル・受け入れフラグ・Codex と Grok）だけを設定ファイルに出したもの。このリポジトリ自身の `.claude/hooks/guard.py` は、この PR では変えていない。
