# RELEASE_CHECKLIST — 公開前チェック（草案）

> Cursor は草案を作るだけ。**Publish・Audience の変更・公開判断は人間のみ。**
> 公開順は Private → Limited（Playtesters）→ 条件を満たした Audience（NFR-4.1）。**PASS するまで Publish しない。**

## 1. ゲート

- [ ] G1 `REQUIREMENTS_FROZEN` 済み
- [ ] G3 `REVIEW_PASS`: `review_feedback/latest.json` が blocker 0・憲章 BLOCK 0
- [ ] 版ごとの受け入れ（2026-12-22 から G4 に代わる関門）: `/qa-regression release` の全数が FAIL 0、NOT RUN は理由つきの一覧、ディレクターの最終講評（`docs/harness/STUDIO_ORG.md` 5 章）。小 5 のプレイテスト（`PLAYTEST_PLAN.md`）は、できたときに別に記録する（版ごとの必須ではない）

## 2. コード・ビルド

- [ ] `rojo build` が通る
- [ ] 型エラー・Output のエラーなし
- [ ] `src` に API キー・Webhook・秘密なし（`Secret` / `HttpService` を grep）
- [ ] `HttpService` を使っていない（MVP）
- [ ] スコア・勝敗・進行がサーバー権威（クライアントの生値を信じない）
- [ ] 2 人以上の対戦・スマホ実機など、人だけが確かめられる項目を NOT RUN の一覧で見た（`passes` は公開の関門ではない・2026-12-22）

## 3. 子ども体験（憲章）

- [ ] 1 セッション 8〜15 分で区切れる・1 ラウンド 2〜4 分
- [ ] スポーン後 20 秒以内に操作できる
- [ ] 結果から 5 秒以内に再戦できる。「もう一回」と「ロビーへ」が同じ強さ
- [ ] 課金 UI・ガチャ・外部 URL ボタンなし（子ども画面）
- [ ] 流血・KO 演出・武器・罵倒なし
- [ ] 連続日数・「やめたら損」文言なし
- [ ] TextChat は無効または定型文のみ。Studio 設定のスクリーンショットを残した
- [ ] 画面文言は、小 5 までに習う漢字は漢字で、小 6 以上の漢字はひらがな（`python scripts/check-kids-kanji.py` が OK）。**道場**を使っていない
- [ ] Loadout は見た目だけ。能力値・スコア・勝率に影響しない
- [ ] 「AI」「ChatGPT」・モデル名を出していない

## 4. 権利・素材

- [ ] 他社 IP・ロゴ・未許諾 BGM なし
- [ ] Creator Store の素材は**ライセンス証跡**を残した（NFR-1.3）
- [ ] 題名・商標の確認（Roblox 表示名。要確認）

## 5. Creator Dashboard（人間）

- [ ] 年齢設定・質問票の回答
- [ ] 体験の説明・ルールを日本語で記載（FR-4.2）。保護者向け FAQ と一致
- [ ] 通報・問い合わせ導線（ロビー看板と Dashboard の両方・FR-4.3）
- [ ] ID 確認・2FA・Premium 等の条件を確認（NFR-4.2）
- [ ] Audience を変える前に承認を得た（署名つき確認表 D-8）

## 6. 公開後に見る数字（要確認）

初回プレイ完了率・再戦率・1 プレイ時間の中央値・操作エラー率・保護者からの問い合わせ・不適切な報告。**長い滞在を成功にしない。** 大きな変更は 1 週に 1 件まで。
