# 音の出どころ（SOUND-001）

ゲームの効果音と BGM は、Roblox のクリエイターストアにある、**Roblox と契約した会社の音源**だけを使っています。自分では音を上げていません。
番号は `src/shared/Config.luau` の `Config.SOUND.IDS` に入っています。聞くには `https://create.roblox.com/store/asset/<番号>` を開きます。

- 効果音: **Pro Sound Effects**（クリエイターストアの作成者 `ProSoundEffects`・ID 7462895450）
- 音楽: **APM Music**（クリエイターストアの作成者 `APMOfficial`・ID 7462718749）

どちらも Roblox が体験の中で使えるように配っている音源です（2026-11-24 にクリエイターストアの検索で作成者を確認）。ほかのユーザーが上げた音は、出どころが分からないので使いません（ほかのゲームから取った音がまじっているため）。

| 使う場面 | キー | 音の名前（クリエイターストア） | 番号 |
|---|---|---|---|
| 技を出した | `swing` | Whoosh Heavy Punches 1・2・3・7 | 9120728815・9120728883・9120729007・9120729339 |
| 軽く当たった | `hit_light` | Boxing Hits 14・18・19・8・10・24 | 9113573976・9113576289・9113568795・9113575800・9113575851・9113574645 |
| 強く当たった | `hit_heavy` | Punch Kit Beefy Hit 1・2・3・4・5 | 9117969584・9117969687・9117969717・9117969878・9117969892 |
| リングの外へ出た | `ringout` | Slide Whistle 6 | 9119198150 |
| 試合のはじまり | `bell` | Bell Rings 1 | 9113421646 |
| 試合の終わり | `fanfare` | Winner（APM・5 秒） | 1844584698 |
| 試合の終わり（小さく重ねる） | `cheer` | Wrestling Crowd 4 | 9120974402 |
| お題クリア | `clear` | Synth Sparkle Tone High Pitch Bell Tone Ding | 9126073001 |
| ボタン | `click` | Switch Click On Or Off Toggle Button 1 | 9119717529 |
| ジムと街の BGM | `bgm_lobby` | Fun Arcade（APM・169 秒） | 1843599021 |
| 試合中の BGM | `bgm_match` | Starburst（APM・155 秒） | 1841067508 |

## 選び方と、まだ人の耳で確かめていないこと

- 名前・長さ・作成者で選びました。**Claude は音を聞けないので、実際の聞こえ方は人の耳での確認が必要です**（とくに BGM に歌が入っていないか・当たりの音が痛そうに聞こえないか・スライドホイッスルの向き）。
- 入れかえるときは、同じ 2 つの作成者の音から選び、この表と `Config.SOUND.IDS` を直します。
- 暴力の表現にしない: 当たりの音はグローブやミットの音。悲鳴・骨・血を思わせる音は選ばない（`docs/SAFETY_MATRIX.md`）。
