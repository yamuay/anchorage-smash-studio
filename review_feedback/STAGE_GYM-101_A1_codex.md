### GYM-101

- **minor** 変更範囲に座標変換漏れは見当たりません。斜め壁・ガラスは手動で水平倍率を適用済み。リング中心・スポーン・観戦席も変換済みです。観戦席は中心から約26.7 studsで、HUD半径28内、サーバー許容42内です。カメラは高さ13・後退27で、天井約16 studsとの余裕と縦画面の見切れは実機確認が必要です。`GymShell.luau:72,89` `Arena.luau:14–33` `Config.luau:115–116,156–157`
- **major** リングアウトは実マットの寸法に追従します。外周猶予は1.5 studs固定で、KB_SCALEの1.6→2.26は上向き速度にも効きます。中央・端・高ゲージで飛距離とリングアウトを確認してください。`GymArena.luau:253–256` `SmashCombatService.luau:137–140,209–210,396–405` `Config.luau:129–142`

### GYM-102

- **minor** Variantが欠落・材質不一致なら既定材質に戻りますが、躯体の白寄せ28%は残ります。色補正はVariant解決時だけ適用してください。`GymShell.luau:292–298` `GymPlan.luau:62` [Roblox公式](https://create.roblox.com/docs/reference/engine/classes/BasePart#MaterialVariant)
- **major** PBRのテクスチャ負荷と全員向けBloom・色補正は低性能端末で要計測。材質変更は摩擦にも効くため、リング上の滑りと飛距離も確認してください。`EnvironmentLighting.luau:54–62` `GymProps.luau:44–45` [描画性能](https://create.roblox.com/docs/performance-optimization/microprofiler/tag-table) [材質](https://create.roblox.com/docs/parts/materials)

### P1-MOTION-002

- **blocker** `RegisterKeyframeSequence`の一時IDはStudio専用です。公開環境では攻撃・被弾モーションが再生されず、HUD表示とサーバーの当たり判定は続きます。利用権限のある公開用Animation IDで検証してください。`CombatMotion.luau:89–136` `SmashHud.luau:178–182` [Roblox公式](https://create.roblox.com/docs/reference/engine/classes/KeyframeSequenceProvider#RegisterKeyframeSequence)
- **major** 区分・技の組は検証され、凍結5値とサーバーの計算は維持。ひざの近接条件はクライアントだけです。攻撃通知はクールダウンで制限されますが、マット外でも発生し、命中ごとに被弾の全員配信が増えます。さらにクールダウンはクライアントが区分別、サーバーが共通なので、拒否された入力でもコンボ表示が進みます。`SmashCombatService.luau:215–217,228–249,294–304,441–453` `SmashHud.luau:159–182`
- **minor** 文言は固定で相手名の露出なし。9〜12歳向けには、つかむ形のひざ蹴りとハイキックが頭部への強打に見えないか、被弾演出と合わせて確認してください。`CombatMotionConfig.luau:34–58` `CombatMotionSpecs.luau:110–145`

Studio MCP／Local Server複数クライアント／実機スマホはすべて **NOT RUN**。

GYM-101 — **GO with changes**  
GYM-102 — **GO with changes**  
P1-MOTION-002 — **NO-GO**