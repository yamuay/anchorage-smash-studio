# GODS-CROWD-003 Codex A1（対象 0c5f25e・2026-12-25・PC の scripts/run-codex-review.ps1 で 1/10 回目）

PC のレポートから写した要約。全文は PC の C:\tmp\sync-crowd3-0c5f25e\review_feedback\GODS-CROWD-003_A1_codex.md。

**PASS**（P0・P1 なし）

- P2 着いた直後に進む向きが反転し、回りに入れないことがある（走っていた時間まで回る角に入る）→ 直した: はじめて着いた時刻 arriveT から回る角を数え、前後のはばを 0.8 秒で 0 から上げる。
- P2 遠い相手では、走り出しのおそい仲間が着く前に HP がへる → 直した: ふつうの仲間（おくれ 0・速さ 1 倍）が着くころ（rec.due）までに着くよう、おくれた子は速く走る（ゆれの分 1.15 倍・上限 CHARGE_SPEED の 2 倍）。サーバーの式は変えない。
- P2 ROAM.ENABLED=false でも着く間際の向きが前と変わる → 直した: `if ROAM and rec.arrived and o.foePos`。
- P3 1 倍と 13 倍の切りかえ後、最大 3.8 秒前の大きさの所を目指す → 直した: 行き先は角・割合・足す距離で持ち、距離は毎コマ今の大きさで出す。
