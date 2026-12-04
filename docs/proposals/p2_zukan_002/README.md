# P2-ZUKAN-002 福岡ずかんのカードを名所に広げる（2026-12-04）

オーナー 2026-12-04 09:18 JST「博多駅まわりを直して、図鑑カードも広げて」のうち「図鑑カードも広げて」。
（博多駅まわりのビルの高さは別のスレッドが担当。このブランチは触らない。）

## 変えたこと

| 場所 | 中身 |
|---|---|
| `Config.ZUKAN.IDS` | 博多駅だけ → LandmarkBook の 35 か所ぜんぶ（カードは LandmarkBook の順） |
| `src/shared/ZukanCards.luau`（新） | 名所ごとの `kid`（表・子ども向けのひとこと）・`hist`（裏・大人向けの歴史）・`go`（裏・行き方） |
| `src/client/Zukan.luau` | 取ったカードを押すと大きく出る。表 = 名前とひとこと、「うらを見る」で裏 = 歴史・行き方・（日本語でない人には）短い英語。板 340×240 に UIScale（短い辺 400 で 1 倍、画面からはみ出さない） |

- 保存・通信・数・順位・ごほうびは前と同じく無し（その回だけ）。LandmarkBook の文と id は変えていない。
- `hist` の事実は LandmarkBook の文（出典は `docs/proposals/town010_landmark_coach/README.md`）からだけ取り、新しい数字は足していない。
- ロゴ・お店の名前・鉄道やバスの会社の名前は入れていない（「電車の」「バス停」とよぶ）。
- 字は小 5 までの漢字ルール。駅名も、全部の字が小 5 までなら漢字、ちがえばひらがな（くしだ神社前駅・なかすかわばた駅・ちくぜんまえばる駅 など）。

## 行き方の出典（2026-12-04 にアクセス欄を読んだ）

| id | 行き方 | 出典 |
|---|---|---|
| lm_station | 新幹線・電車・地下鉄の駅、空港から地下鉄約5分 | LandmarkBook（福岡空港の文と同じ） |
| lm_canal | 七隈線 櫛田神社前駅 徒歩約3分 | crossroadfukuoka.jp/spot/12311 |
| lm_yatai | 中洲川端駅 徒歩8分 | gltjp.com/ja/directory/item/14348 |
| lm_kushida | 櫛田神社前駅 徒歩約2分 | crossroadfukuoka.jp/spot/12510 |
| lm_sumiyoshi | 博多駅 徒歩約10分 | crossroadfukuoka.jp/spot/12552 |
| lm_rakusui | 住吉神社のとなり（博多駅から歩ける） | crossroadfukuoka.jp/spot/10009（最寄りのバス停名は会社名なので使わない） |
| lm_tochoji | 祇園駅 徒歩約1分 | crossroadfukuoka.jp/spot/12556 |
| lm_redbrick | 天神駅 徒歩約5分 | crossroadfukuoka.jp/spot/12521 |
| lm_hakozaki | 箱崎宮前駅 徒歩約3分 | crossroadfukuoka.jp/spot/12314 |
| lm_airport | 福岡空港駅（博多駅から約5分） | LandmarkBook |
| lm_fishmarket | 赤坂駅 徒歩約12分 | crossroadfukuoka.jp/spot/12642 |
| lm_porttower | 博多駅からバス約20分「博多ふ頭」 | rurubu.jp/andmore/spot/80037804・city.fukuoka.lg.jp（博多港アクセス） |
| lm_yanagibashi | 渡辺通駅 約3分 | crossroadfukuoka.jp/spot/12640 |
| lm_tenjin / lm_chikagai | 天神駅すぐ／天神駅・天神南駅 直結 | crossroadfukuoka.jp/spot/12308 |
| lm_castle | 赤坂駅・大濠公園駅 徒歩約8分 | crossroadfukuoka.jp/spot/12579 |
| lm_ohori | 大濠公園駅すぐ | 駅名どおり（一般の情報） |
| lm_artmuseum | 大濠公園駅 徒歩約10分 | crossroadfukuoka.jp/spot/12243 |
| lm_yusentei | バス停「友泉亭」徒歩約5分 | crossroadfukuoka.jp/spot/12433 |
| lm_tower | 西新駅 徒歩約20分・博多駅からバス約30分 | crossroadfukuoka.jp/spot/12343・12437 |
| lm_dome / lm_ezo | 唐人町駅 徒歩約15分 | walkerplus.com/spot/ar1040s77767・crossroadfukuoka.jp/spot/12066 |
| lm_citymuseum / lm_beach | 西新駅 徒歩約15分 | crossroadfukuoka.jp/spot/12245・12437 |
| lm_uminaka | 海ノ中道駅からすぐ | crossroadfukuoka.jp/spot/12408 |
| lm_tenmangu | 太宰府駅 徒歩約5分 | crossroadfukuoka.jp/business/learning/12546 |
| lm_kamado_ge | コミュニティバス「内山」すぐ | crossroadfukuoka.jp/spot/10326 |
| lm_homan / lm_kamado_jo | 「内山」から山頂まで徒歩2時間 | tabi-mag.jp/fu0135 |
| lm_kasuga | 春日駅からバス約7分「春日」 | crossroadfukuoka.jp/spot/15811 |
| lm_futami | 九大学研都市駅からバス、下車徒歩約4分 | gltjp.com/ja/directory/item/13295 |
| lm_keya | 筑前前原駅からバス約26分、終点「芥屋」 | crossroadfukuoka.jp/spot/12425（芥屋海水浴場のページ） |
| lm_shiraito | 筑前前原駅からバス、「白糸」から徒歩約25分 | crossroadfukuoka.jp/spot/10063 |
| lm_munakata | 東郷駅からバス15分 | rurubu.jp/andmore/spot/80038476 |
| lm_miyajidake | 福間駅 徒歩25分（バス・タクシー5分） | tabi-mag.jp/fu0168 |

## 確かめたこと

- `scripts/check-kids-kanji.py` OK・`scripts/check-luau-brackets.py` OK・`rojo build` OK（クラウド）。
- 字の入り方（スマホの横向き 844×390・1 倍）: ブラウザで同じ大きさの箱に入れてはかった。表のひとことは全部 24、裏の歴史は全部 14 のまま入る。行き方は 9 か所で 12 → 11 に小さくなる（LandmarkTalk の下限 11 と同じ）。見本の絵はプロジェクトのファイル `zukan-002/phone_mock.png`（Studio の絵ではない）。
- NOT RUN: luau-compile（クラウドでは止められた）・Studio の Play とスマホのエミュレーター（PC 側で見る）。
