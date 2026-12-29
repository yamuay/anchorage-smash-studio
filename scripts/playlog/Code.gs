// PLAY-LOG-001: ゲームのサーバーから届く「だれが・いつ遊んだか」をシート roblox_play_log に書く Apps Script。
// スプレッドシート「神々のセコンド管理用」の 拡張機能 → Apps Script に、このファイルの中身をそのまま貼る。
// 1. setup を 1 回実行（合いことばを作り、シートと見出しを用意し、スプレッドシートの ID と毎日の消去のトリガーを登録する。
//    許可の画面が出たら自分のアカウントで許可）。
//    実行ログに合いことばが出る。
// 2. デプロイ → 新しいデプロイ → 種類「ウェブアプリ」・次のユーザーとして実行「自分」・アクセスできるユーザー「全員」→ デプロイ。
//    出てきた URL の「/macros/s/」より後ろに「?k=合いことば」をつけたものを、Creator Hub の Secrets（PLAY_LOG_URL・ドメイン script.google.com）へ。
//    （showSecret を実行すると、その形の文字がログに出る）
// 決まり: 受けとるのは 入った時刻・出た時刻・秒・UserId・ユーザー名・国と地域（2 文字の符号・H 列。PLAY-LOG-002）と、
// アカウント作成からの日数・言語・Premium か・年齢確認を済ませたか（I〜L 列。PLAY-LOG-006）と、
// 本人確認を済ませたか・入ってきた道すじ（M・N 列。招待／リンクのデータつき／テレポート／ふつう の区分だけ。PLAY-LOG-007）だけ。
// I〜N 列の 1 行目の見出しは ATTR_NAMES のどれか（「アカウント作成からの日数」は「作成日数」でもよい）にしておく。
// M・N 列の見出しがまだ無いシート（PLAY-LOG-006 の形）では A〜L だけ書く。M・N 列を足すときは、
// M 列の前に空の 2 列を挿入して（右の式や表を O 列より右へ動かして）から、M1:N1 に 2 つの見出しをまとめて貼る
// （1 つずつ入れると、片方だけの間は 書く・消す が止まる。2 つそろえば次から自動でもどる）。
// 一度その見出しで書いたあとに見出しを消す・変えると、行がずれないように 書く・消す を全部止める
// （ゲームの記録は届かず sheet_header のエラーになり、毎日の purgeOld も失敗してメールが来る）。
// そのときは見出しを ATTR_NAMES のどれかにもどす（止まっていた間の記録はゲームのサーバーが送り直す。削除の依頼は控えから消し直す）。
// 形がちがう行は捨てる（国の符号の形がちがうときは空にする）。
// Roblox の「削除の権利（Right to Erasure）」の Webhook（同じ URL・同じ合いことば）が来たら、その UserId の行をすべて消す。
// 消したあとで、ゲームのサーバーの送り直しの束が遅れて届いても、依頼より前の行は書かない
// （UserId のハッシュと依頼の時刻だけを、依頼ごとに 1 つの Script Property「ER_ハッシュ_印」に残す。
//  同じ人の依頼が何回来ても別のキーになり、読むときは同じ人のいちばん新しい時刻を使う。前の版のキー「ER_ハッシュ」も読む。
//  消すのはキーごとに時刻を見て、KEEP_DAYS 日より古いものだけ。1 つのプロパティは 9KB までなので、まとめず分ける）。
// すでにあるシートに H 列の見出しが無ければ、次に書くときに足す。
// 書く・消すあとは、ロックを外す前に SpreadsheetApp.flush() で確定する（次の処理が古い行の位置を読まないように）。
// 合いことばがちがう・同じ束が 2 回来たときは書かない（束の id を G 列に残してくらべる）。
// KEEP_DAYS 日より古い行は毎日のトリガー（purgeOld）で消す（記録が来ない日も消える）。
// Web アプリの中では getActiveSpreadsheet が使えないので、setup で保存した ID で開く。
// 書く行は「A 列（入った時刻）の最後のデータの次」。M 列より右に式（ARRAYFORMULA など）や表を足しても、
// sh.getLastRow() はそれをふくめて数えるので使わない（2026-12-13、1000 行目より下に飛んだ不具合）。
// 書く・消すのは A〜H 列と I〜N 列（PLAY-LOG-006・007 の属性）だけ。その右はさわらない（行ごと消さず、セルだけ消して上へ詰める）。

var SHEET_NAME = 'roblox_play_log';
var KEEP_DAYS = 180;
var HEADER = ['入った時刻（日本時間）', '出た時刻（日本時間）', '遊んだ時間（分）', 'Roblox UserId', 'ユーザー名', '記録した時刻', '束の id', '国・地域'];
// PLAY-LOG-006: 1 人ずつの属性は I〜L 列（オーナー 2026-12-25「roblox_play_log のI列以降に挿入して」で 4 列を挿入ずみ。
// 日付・国名の式と国の表は M〜P 列へ動いた）。見出しの決まりは attrMode_ とファイルの先頭の説明
// PLAY-LOG-007: 本人確認・入ってきた道すじを M・N 列に足す（オーナー 2026-12-25「おすすめの A と B を『年齢確認』の右（M・N 列）に足して」）
var ATTR_COL = 9;
var ATTR_HEADER = ['アカウント作成からの日数', '言語', 'Premium', '年齢確認', '本人確認', '入ってきた道すじ'];
// 見出しとして受けつける名前（列ごと。最初が新しいシートに書く名前）。
// オーナーが I1 を「作成日数」に短くしたら、書くのが止まった（2026-12-25 13:32 ごろ）ので、短い名前も受けつける
var ATTR_NAMES = [
  ['アカウント作成からの日数', '作成日数'],
  ['言語'],
  ['Premium'],
  ['年齢確認'],
  ['本人確認'],
  ['入ってきた道すじ', '道すじ']
];
var ATTR_V1 = 4; // PLAY-LOG-006 の列の数（I〜L）
var TIME_RE = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/;

function setup() {
  var props = PropertiesService.getScriptProperties();
  var token = props.getProperty('TOKEN');
  if (!token) {
    token = Utilities.getUuid().replace(/-/g, '') + Utilities.getUuid().replace(/-/g, '');
    props.setProperty('TOKEN', token);
  }
  props.setProperty('SHEET_ID', SpreadsheetApp.getActiveSpreadsheet().getId());
  getSheet_();
  // 毎日 1 回の消去（すでにあれば作らない）
  var has = ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'purgeOld'; });
  if (!has) {
    ScriptApp.newTrigger('purgeOld').timeBased().everyDays(1).atHour(4).inTimezone('Asia/Tokyo').create();
  }
  Logger.log('合いことば: ' + token);
}

function showSecret() {
  var token = PropertiesService.getScriptProperties().getProperty('TOKEN');
  var url = ScriptApp.getService().getUrl() || '';
  var m = url.match(/\/macros\/s\/([^\/]+)\/(exec|dev)/);
  if (!token || !m) {
    Logger.log('先に setup の実行とウェブアプリのデプロイをしてください');
    return;
  }
  Logger.log('Secrets に入れる文字: ' + m[1] + '/exec?k=' + token);
  if (m[2] !== 'exec') Logger.log('（注意）URL が /dev でした。デプロイの画面のウェブアプリの URL の ID を使ってください');
}

function getSheet_() {
  var id = PropertiesService.getScriptProperties().getProperty('SHEET_ID');
  var ss = id ? SpreadsheetApp.openById(id) : SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss.getSheetByName(SHEET_NAME);
  if (!sh) {
    sh = ss.insertSheet(SHEET_NAME);
  }
  if (sh.getLastRow() === 0) {
    sh.appendRow(HEADER.concat(ATTR_HEADER));
    sh.setFrozenRows(1);
    // 時刻・ID・名前は文字のまま（日付や数に変えられないように。古い行を消すときに文字でくらべる）
    sh.getRange('A:B').setNumberFormat('@');
    sh.getRange('D:H').setNumberFormat('@');
  } else if (sh.getLastColumn() < HEADER.length) {
    // 前の版のシート（G 列まで）に H 列の見出しを足す
    sh.getRange(1, HEADER.length).setValue(HEADER[HEADER.length - 1]);
    sh.getRange('H:H').setNumberFormat('@');
  }
  return sh;
}

// I〜N 列の形（見出しで確かめる。書く・消す前に毎回 1 回だけ見る）:
//   'attrs6' … I〜N の見出しが ATTR_NAMES のとおり。A〜N を 1 つの範囲として、いっしょに書く・消す
//   'attrs4' … I〜L は ATTR_NAMES のとおりで、M・N の見出しに M・N 列の名前が 1 つもなく、
//              このスクリプトがまだ一度も 'attrs6' を見ていない（M・N 列を足す前のシート）。A〜L だけ書く・消す
//   'legacy' … I〜N の見出しに属性の名前が 1 つもなく、このスクリプトがまだ一度も 'attrs4' か 'attrs6' を見ていない
//              （属性の列を足す前のシート）。A〜H だけ書く・消す
//   'broken' … 属性の名前が一部だけある・順番がちがう、または一度見た形のあとに見出しが消えた・変わった。
//              A〜H と属性の列の行がずれて、別の子の行に属性がつくおそれがあるので、書かない・消さない
//              （エラーにして、オーナーが見出しを直すまで止める）
var ATTRS_SEEN_KEY = 'ATTRS_SEEN'; // I〜L を見た（PLAY-LOG-006）
var ATTRS6_SEEN_KEY = 'ATTRS6_SEEN'; // I〜N を見た（PLAY-LOG-007）
function attrNameOk_(i, v) {
  return ATTR_NAMES[i].indexOf(String(v).trim()) >= 0;
}
function attrNameAny_(v, from, to) {
  for (var i = from; i < to; i++) if (attrNameOk_(i, v)) return true;
  return false;
}
function attrMode_(sh) {
  var props = PropertiesService.getScriptProperties();
  var n = ATTR_HEADER.length;
  var w = Math.min(n, Math.max(0, sh.getMaxColumns() - ATTR_COL + 1));
  var got = w > 0 ? sh.getRange(1, ATTR_COL, 1, w).getDisplayValues()[0] : [];
  while (got.length < n) got.push('');
  var okAt = function (i) { return attrNameOk_(i, got[i]); };
  var v1 = true;
  for (var i = 0; i < ATTR_V1; i++) if (!okAt(i)) v1 = false;
  var v2 = v1;
  for (var k = ATTR_V1; k < n; k++) if (!okAt(k)) v2 = false;
  if (v2) {
    if (props.getProperty(ATTRS6_SEEN_KEY) !== '1') props.setProperty(ATTRS6_SEEN_KEY, '1'); // 移ったことを残す
    if (props.getProperty(ATTRS_SEEN_KEY) !== '1') props.setProperty(ATTRS_SEEN_KEY, '1');
    return 'attrs6';
  }
  if (props.getProperty(ATTRS6_SEEN_KEY) === '1') return 'broken'; // M・N を足したあとに見出しが消えた・変わった
  // M・N の見出しに属性の名前（どの列のものでも）が 1 つでもあれば、足しかけ・ずれ
  var newAny = false;
  for (var m = ATTR_V1; m < n; m++) if (attrNameAny_(got[m], 0, n)) newAny = true;
  if (v1 && !newAny) {
    if (props.getProperty(ATTRS_SEEN_KEY) !== '1') props.setProperty(ATTRS_SEEN_KEY, '1');
    return 'attrs4';
  }
  if (props.getProperty(ATTRS_SEEN_KEY) === '1') return 'broken'; // 移ったあとに見出しが消えた・変わった
  var any = got.some(function (v) { return attrNameAny_(v, 0, n); });
  return any ? 'broken' : 'legacy';
}

// 書く・消す列の数（A 列から）。'broken' ならエラー
function dataWidth_(sh) {
  var mode = attrMode_(sh);
  if (mode === 'broken') {
    console.error('roblox_play_log の I〜N 列の見出しが「' + ATTR_HEADER.join('・') + '」とちがいます。直すまで書く・消すを止めます');
    throw new Error('sheet_header');
  }
  if (mode === 'attrs6') return ATTR_COL + ATTR_HEADER.length - 1;
  if (mode === 'attrs4') return ATTR_COL + ATTR_V1 - 1;
  return HEADER.length;
}

// A 列の最後のデータの行（見出しだけなら 1）。属性の列より右の式や表は数えない
function lastDataRow_(sh) {
  var max = sh.getMaxRows();
  var bottom = sh.getRange(max, 1);
  if (bottom.getDisplayValue() !== '') return max;
  return bottom.getNextDataCell(SpreadsheetApp.Direction.UP).getRow();
}

// A〜H 列（属性の列があれば A〜L か A〜N 列を 1 つの範囲で）のその行だけを消して下を上へ詰める（その右の式や表は動かさない）。
// width は dataWidth_ で先に決めた数（1 回の処理のあいだは同じ数を使う）
function deleteDataRows_(sh, row, n, width) {
  sh.getRange(row, 1, n, width).deleteCells(SpreadsheetApp.Dimension.ROWS);
}

function reply_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}

function doGet() {
  return reply_({ ok: false, error: 'post_only' });
}

function doPost(e) {
  var token = PropertiesService.getScriptProperties().getProperty('TOKEN');
  if (!token || !e || !e.parameter || e.parameter.k !== token) {
    return reply_({ ok: false, error: 'bad_key' });
  }
  var data;
  try {
    data = JSON.parse(e.postData.contents);
  } catch (err) {
    return reply_({ ok: false, error: 'bad_json' });
  }
  if (data && typeof data.EventType === 'string') {
    return onRobloxWebhook_(data);
  }
  // ゲームのサーバーが前に失敗したときの短い符号（例 not_json:302）。実行ログに出して原因を調べる（PLAY-LOG-005）。
  // 決まった形（英小文字と _ と HTTP の番号）だけを出す
  if (data && typeof data.diag === 'string' && /^[a-z_]{1,24}:(\d{3}|-)$/.test(data.diag)) {
    console.log('diag ' + data.diag);
  }
  if (!data || data.v !== 1 || typeof data.batch !== 'string' || !Array.isArray(data.rows) || data.rows.length > 100) {
    return reply_({ ok: false, error: 'bad_shape' });
  }
  var batchId = String(data.batch).slice(0, 64);
  if (data.kind === 'steps') {
    return onSteps_(data.rows, batchId);
  }
  var cache = CacheService.getScriptCache();
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(20000)) {
    return reply_({ ok: false, error: 'busy' });
  }
  try {
    var sh = getSheet_();
    var width;
    try {
      width = dataWidth_(sh); // 見出しがおかしいときは書かない（ゲームはあとで送り直す）
    } catch (err) {
      return reply_({ ok: false, error: 'sheet_header' });
    }
    if (cache.get('b_' + batchId) || seen_(sh, batchId)) {
      return reply_({ ok: true, dup: true }); // 送り直しの束。もう書いてある
    }
    var now = Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
    var erased = loadErased_();
    var out = [];
    data.rows.forEach(function (r) {
      if (!r) return;
      var joined = String(r.joined || '');
      var left = String(r.left || '');
      var sec = Number(r.seconds);
      var uid = String(r.userId || '');
      var name = String(r.name || '');
      var country = String(r.country || '');
      if (!/^[A-Z]{2}$/.test(country)) country = ''; // 2 文字の大文字だけ（式としてよまれないように）
      if (!TIME_RE.test(joined) || !TIME_RE.test(left)) return;
      if (!isFinite(sec) || sec < 0 || sec > 86400 * 7) return;
      if (!/^-?\d{1,20}$/.test(uid)) return; // Studio のテストは負の ID
      if (!/^[A-Za-z0-9_]{1,20}$/.test(name)) return; // Roblox のユーザー名の形だけ（式としてよまれないように）
      var erasedAt = erased[hashUid_(uid)];
      if (erasedAt && joined <= erasedAt) return; // 削除の依頼より前に入った遊びの行は、遅れて届いても書かない
      var row = [joined, left, Math.round(sec / 6) / 10, uid, name, now, batchId, country];
      out.push(width > HEADER.length ? row.concat(attrRow_(r).slice(0, width - HEADER.length)) : row); // A〜L か A〜N を 1 行でいっしょに書く
    });
    if (out.length > 0) {
      var start = lastDataRow_(sh) + 1;
      var need = start + out.length - 1 - sh.getMaxRows();
      if (need > 0) sh.insertRowsAfter(sh.getMaxRows(), need); // シートの行が足りなければ足す
      sh.getRange(start, 1, out.length, width).setValues(out);
    }
    SpreadsheetApp.flush(); // 確定できてから「書いた束」として控える（失敗したらここで例外になり、控えない。Codex A5 P2）
    cache.put('b_' + batchId, '1', 21600);
    return reply_({ ok: true, n: out.length });
  } finally {
    SpreadsheetApp.flush(); // 書いた・消した行を確定してからロックを外す（Codex A4 P2）
    lock.releaseLock();
  }
}

// link は「招待でないのに LaunchData がある」、teleport は「SourcePlaceId か SourceGameId がある」（同じゲームの中の移動もふくむ）。
// データのない共有リンクは normal と見分けられない（Codex PLAY-LOG-007 A1）
var JOIN_VIA = { invite: '招待', link: 'リンクのデータつき', teleport: 'テレポート', normal: 'ふつう' };
// 属性 1 行（I〜N 列）。古い版のゲームから届いた行・形がちがう値は空
function attrRow_(r) {
  var age = r.accountAge;
  var loc = String(r.locale || '');
  return [
    typeof age === 'number' && isFinite(age) && age >= 0 && age <= 20000 ? Math.floor(age) : '',
    /^[a-z]{2,3}[a-z0-9_-]{0,9}$/.test(loc) ? loc : '',
    r.premium === true ? 'Premium' : r.premium === false ? 'なし' : '',
    r.ageChecked === true ? '済み' : r.ageChecked === false ? 'まだ' : '',
    r.verified === true ? '済み' : r.verified === false ? 'まだ' : '',
    Object.prototype.hasOwnProperty.call(JOIN_VIA, r.joinVia) ? JOIN_VIA[r.joinVia] : '' // 決まった 4 つの区分だけ（ほかの文字は書かない）
  ];
}

// PLAY-STEPS-001: 1 回の遊びの行動のまとめ（名前・UserId・国なし）をシート roblox_play_steps に書く。
// オーナー 2026-12-21「行動の記録を、名前と ID なしで自分のシートにも残してよいですか」→「シートにも残す」。
// 列: 日と時間帯（6 時間ごと）・遊んだ秒・はじめての人か・出た時にしていた事・した事（英字:秒 をカンマで）・place の版。
// プレイの記録（roblox_play_log）と行をつなげにくくする決まり:
//   ・記録した時刻も束の id も書かない。
//   ・届いた行はすぐ書かず、スクリプトのプロパティにためて、STEPS_MIN 行たまったら順番をまぜてまとめて書く
//     （プレイの記録と同じ時に 1 行ずつ増えない・ならび順が同じにならない）。
//   ・それでも、来る人が少ないと遊んだ長さから同じ回だと分かりうる（SAFETY_MATRIX に書いた残る限界）。
// 形がちがう行は捨てる。同じ束は 2 回受けない（キャッシュと、さいきんの束の id の控え）。
// KEEP_DAYS 日より古い行は 1 日 1 回の purgeOld で消す。
// 返事には kind: 'steps' と、受けた数 n・捨てた数 drop を入れる（ゲーム側は kind のない返事＝古い版の受け口 を「届いていない」とあつかう）
var STEPS_SHEET = 'roblox_play_steps';
var STEPS_HEADER_BASE = ['日と時間帯（日本時間・6 時間ごと）', '遊んだ秒', 'はじめての人か', '出た時にしていた事', 'した事（英字:入ってからの秒）', 'place の版'];
// PLAY-STEPS-003（オーナー 2026-12-25）: 今の 6 列の右に 4 列を足す（前の 6 列の意味と順番は変えない）。
// 新しい列のない古い行（古い版のゲーム・STEPS_DETAIL = false）は、足した 4 列を空にして今までどおり受ける。
// 見出しの 4 列は、新しい列のある行をはじめて書く時に足す（それまでのシートは 6 列のまま）
var STEPS_HEADER_MORE = ['様子のならび（英字:入ってからの秒）', 'ラッシュ終了理由', 'ラッシュの破壊（開始後の秒:累計・first=最初の破壊までの秒）', '回数（技・ビル）'];
var STEPS_HEADER = STEPS_HEADER_BASE.concat(STEPS_HEADER_MORE);
// 新しい列に入れてよい英字（ゲームの Config.PLAY_LOG と同じ。名前らしい文字列・式・空白・日本語は通さない）
var STEPS_FLOW_STATES = ['none', 'try', 'townSpar', 'town13', 'town1', 'match', 'ready', 'townWalk', 'gym', 'other'];
var STEPS_RUSH_END = ['full', 'shrink', 'leaveTown', 'unequip', 'pair', 'noBody', 'quit', 'other'];
var STEPS_FLOW_RE = new RegExp('^(' + STEPS_FLOW_STATES.join('|') + '):\\d{1,5}(,(' + STEPS_FLOW_STATES.join('|') + '):\\d{1,5}){0,39}$');
var STEPS_RUSH_RE = /^s5:(\d{1,3}),s10:(\d{1,3}),s15:(\d{1,3}),s20:(\d{1,3}),s30:(\d{1,3})(,first:(\d{1,3}))?$/;
var STEPS_COUNT_RE = /^attack:\d{1,5},building:\d{1,5}$/;
// Codex A2 P2: 新しい列のある行は、前からの列「出た時にしていた事」「した事」も決まった英字だけを通す（名前らしい文字列を書かない）。
// STEPS_ACTS はゲームの Config.PLAY_TRACK.ACTS と同じ（ゲームに印を足す時は、先にここへ足して Apps Script を新しい版にする。
// scripts/test-playsteps.py が 2 つの表がそろっているかを確かめる）。新しい列のない古い行は今までどおり
var STEPS_LAST_STATES = ['none', 'try', 'townSpar', 'town13', 'town1', 'match', 'ready', 'townWalk', 'gym'];
var STEPS_ACTS = ['attack', 'tryStart', 'trySmash', 'tryCombo', 'tryToGym', 'building', 'vehicle', 'grow', 'haniwa', 'god', 'rest',
  'match', 'sparWin', 'landmark', 'warp', 'mission', 'rankUp', 'foeCome', 'rushStart', 'rushDone', 'rushAgain', 'rushTeam',
  // NAV-STORY-001 のミッションの印（st1〜st9）と RUSH-STAGE-001 のステージの印（sg1〜sg10）。ここにない印が 1 つでもある行は、まるごと捨てられる
  'st1', 'st2', 'st3', 'st4', 'st5', 'st6', 'st7', 'st8', 'st9',
  'sg1', 'sg2', 'sg3', 'sg4', 'sg5', 'sg6', 'sg7', 'sg8', 'sg9', 'sg10'];
var STEPS_MIN = 5; // この行数がたまるまでシートに書かない
var STEPS_STATE_KEY = 'STEPS_STATE'; // ためている行 w と、さいきん受けた束の id s（JSON・1 つのプロパティ。大きい時は分ける）
// PLAY-STEPS-003（Codex A1 P1）: 1 行が長くなった（新しい列は多くて 約 1.1KB）ので、控えが 1 つのプロパティ（約 9KB）に入らない時は
// STEPS_STATE_1・STEPS_STATE_2… に分けて 1 回の setProperties で書き、STEPS_STATE には分けた数 {"c":n} だけを書く。
// 前の版にあった「大きさをこえたら 5 行にたりなくても書き出す」（STEPS_WAIT_BYTES）はやめた（いつも 5 行たまってから書く）
var STEPS_PROP_MAX = 8000; // 1 つのプロパティに書く文字の数の上限（Apps Script は 1 つ 約 9KB まで・日本語なしの JSON）
var STEPS_SEEN_MAX = 60; // 束の id の控えの数（ゲーム側の送り直しは 3 回・長くて 20 分ほど。キャッシュ 6 時間と合わせて足りる）

function stepsSheet_(create) {
  var id = PropertiesService.getScriptProperties().getProperty('SHEET_ID');
  var ss = id ? SpreadsheetApp.openById(id) : SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss.getSheetByName(STEPS_SHEET);
  if (!sh) {
    if (!create) return null;
    sh = ss.insertSheet(STEPS_SHEET);
  }
  if (create && sh.getLastRow() === 0) {
    sh.appendRow(STEPS_HEADER_BASE);
    sh.setFrozenRows(1);
    sh.getRange('A:A').setNumberFormat('@');
    sh.getRange('C:E').setNumberFormat('@');
  }
  return sh;
}

// PLAY-STEPS-003: 見出しの右に 4 列を足す（G〜J。もうあれば何もしない）。文字の列として書く（式としてよまれない）
function stepsHeaderMore_(sh) {
  var base = STEPS_HEADER_BASE.length;
  if (sh.getMaxColumns() < STEPS_HEADER.length) sh.insertColumnsAfter(sh.getMaxColumns(), STEPS_HEADER.length - sh.getMaxColumns());
  var got = sh.getRange(1, base + 1, 1, STEPS_HEADER_MORE.length).getDisplayValues()[0];
  if (got.join('') === STEPS_HEADER_MORE.join('')) return;
  sh.getRange(1, base + 1, 1, STEPS_HEADER_MORE.length).setValues([STEPS_HEADER_MORE]);
  sh.getRange('G:J').setNumberFormat('@');
}

// 新しい列が 1 つでも来ているか（古い行は 4 つともない）
function stepsHasMore_(r) {
  return ['flow', 'rushEnd', 'rush', 'counts'].some(function (k) {
    return Object.prototype.hasOwnProperty.call(r, k);
  });
}

// PLAY-STEPS-003: 新しい 4 列を確かめる。正しければ [様子, 理由, 破壊, 回数]、ちがえば null（行ごと捨てる）
function stepsMore_(r) {
  if (typeof r.flow !== 'string' || typeof r.rushEnd !== 'string' || typeof r.rush !== 'string' || typeof r.counts !== 'string') return null;
  if (r.flow.length > 1000 || (r.flow !== '' && !STEPS_FLOW_RE.test(r.flow))) return null;
  if (r.rushEnd !== '' && STEPS_RUSH_END.indexOf(r.rushEnd) < 0) return null;
  if ((r.rushEnd === '') !== (r.rush === '')) return null; // ラッシュをしていない回は両方空・した回は両方ある
  if (r.rush !== '') {
    var m = STEPS_RUSH_RE.exec(r.rush);
    if (!m) return null;
    for (var i = 2; i <= 5; i++) {
      if (Number(m[i]) < Number(m[i - 1])) return null; // 累計なので へらない
    }
    // PLAY-STEPS-003（Codex A1 P2）: 最初の破壊の秒と累計が合うか。ゲームは秒を切り捨てるので、first 秒の破壊は
    // first+1 秒より前にあった → first より大きい区切り（5・10・15・20・30 秒）には 1 以上入っている。first が無ければ全部 0
    var at = [5, 10, 15, 20, 30];
    var first = m[7] === undefined ? null : Number(m[7]);
    // Codex A2 P2: ゲームは 30 秒（いちばん後ろの区切り）までの破壊だけを数え、first もその破壊で決める。
    // だから first は 30 まで、first があれば 30 秒までの累計は 1 以上、なければ 0
    if (first !== null && first > at[at.length - 1]) return null;
    if ((first === null) !== (Number(m[5]) === 0)) return null;
    for (var b = 0; b < at.length; b++) {
      var hits = Number(m[b + 1]);
      if (first === null ? hits > 0 : (at[b] > first && hits < 1)) return null;
      if (first !== null && hits > 0 && first > at[b]) return null; // その区切りまでに破壊があるのに、最初がそれよりあと
    }
  }
  if (!STEPS_COUNT_RE.test(r.counts)) return null;
  return [r.flow, r.rushEnd, r.rush, r.counts];
}

// 書く行を 10 列にそろえる（前の版の受け口でためていた 6 列の行は、右を空に）
function stepsPad_(row) {
  var out = row.slice(0, STEPS_HEADER.length);
  while (out.length < STEPS_HEADER.length) out.push('');
  return out;
}

// 行 1 つを確かめて、シートに書く形にする。形がちがえば null
function stepsRow_(r, today, oldest) {
  if (!r || typeof r !== 'object') return null;
  if (typeof r.hour !== 'string' || typeof r.seconds !== 'number' || typeof r['new'] !== 'string' || typeof r.last !== 'string' || typeof r.steps !== 'string') return null;
  var m = /^(\d{4})-(\d{2})-(\d{2}) (00|06|12|18)$/.exec(r.hour);
  if (!m) return null;
  var dt = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  if (dt.getUTCMonth() !== Number(m[2]) - 1 || dt.getUTCDate() !== Number(m[3])) return null; // ない日
  var day = r.hour.slice(0, 10);
  if (day > today || day < oldest) return null; // 先の日・消す期限より古い日
  var sec = r.seconds;
  if (!isFinite(sec) || sec < 0 || sec > 86400 || sec % 5 !== 0) return null;
  if (!/^(new|back|unknown)$/.test(r['new'])) return null;
  if (!/^[A-Za-z][A-Za-z0-9]{0,15}$/.test(r.last)) return null;
  if (r.steps.length > 1000) return null;
  if (r.steps !== '' && !/^[A-Za-z][A-Za-z0-9]{0,15}:\d{1,5}(,[A-Za-z][A-Za-z0-9]{0,15}:\d{1,5}){0,49}$/.test(r.steps)) return null; // 英字:数 だけ（式としてよまれない）
  var ver = (typeof r.ver === 'number' && isFinite(r.ver) && r.ver >= 0 && r.ver <= 1000000) ? Math.round(r.ver) : 0;
  var base = [r.hour, sec, r['new'], r.last, r.steps, ver];
  if (!stepsHasMore_(r)) return base; // 古い行（6 列）は今までどおり
  // Codex A2 P2: 新しい列のある行は、前からの 2 つの列も決まった英字だけ（名前らしい文字列を書かない）
  if (STEPS_LAST_STATES.indexOf(r.last) < 0) return null;
  if (r.steps !== '' && !r.steps.split(',').every(function (x) { return STEPS_ACTS.indexOf(x.split(':')[0]) >= 0; })) return null;
  var more = stepsMore_(r);
  return more ? base.concat(more) : null; // 新しい列がある行は、決まった英字と数だけを通す
}

// ためている行 w・さいきん受けた束の id s・シートに書いている途中の行 p を、1 つのプロパティで読み書きする。
// 読めない・形がこわれている時は例外にする（空にもどして、ためた行と控えを失わないように。ゲーム側があとで送り直す）
function loadStepsState_(props) {
  var raw = props.getProperty(STEPS_STATE_KEY);
  if (!raw) return { w: [], s: [], p: [] };
  var v = JSON.parse(raw);
  if (v && typeof v.c === 'number') {
    // PLAY-STEPS-003: 分けて書いた控え。1 つでも欠けていたら例外（空にもどさない）
    if (!(v.c >= 1 && v.c <= 50 && Math.floor(v.c) === v.c)) throw new Error('steps_state');
    var parts = [];
    for (var i = 1; i <= v.c; i++) {
      var part = props.getProperty(STEPS_STATE_KEY + '_' + i);
      if (typeof part !== 'string') throw new Error('steps_state');
      parts.push(part);
    }
    v = JSON.parse(parts.join(''));
  }
  if (!v || !Array.isArray(v.w) || !Array.isArray(v.s)) throw new Error('steps_state');
  return { w: v.w, s: v.s, p: Array.isArray(v.p) ? v.p : [] };
}

// PLAY-STEPS-003（Codex A1 P1）: 控えを書く。STEPS_PROP_MAX 文字をこえる時は分けて、1 回の setProperties で書く
// （分けた物と数を同時に書きかえる。のこった前の分の STEPS_STATE_n は、そのあとで消す）
function saveStepsState_(props, state) {
  var json = JSON.stringify(state);
  var put = {};
  var n = 0;
  if (json.length <= STEPS_PROP_MAX) {
    put[STEPS_STATE_KEY] = json;
  } else {
    for (var i = 0; i < json.length; i += STEPS_PROP_MAX) {
      n++;
      put[STEPS_STATE_KEY + '_' + n] = json.slice(i, i + STEPS_PROP_MAX);
    }
    put[STEPS_STATE_KEY] = JSON.stringify({ c: n });
  }
  props.setProperties(put);
  for (var k = n + 1; k <= 50; k++) {
    if (props.getProperty(STEPS_STATE_KEY + '_' + k) === null) break;
    props.deleteProperty(STEPS_STATE_KEY + '_' + k);
  }
}

// 行動の記録だけのロック。プレイの記録・削除の依頼（スクリプトのロック）を待たせない。
// このウェブアプリはいつもオーナーとして動くので、ユーザーのロックは行動の記録どうしで 1 つ
function stepsLock_() {
  return LockService.getUserLock();
}

// ためている行から、消す期限より古い日の行を外す
function freshSteps_(wait, oldest) {
  return wait.filter(function (r) {
    return Array.isArray(r) && typeof r[0] === 'string' && r[0].slice(0, 10) >= oldest;
  });
}

function onSteps_(rows, batchId) {
  if (!/^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$/.test(batchId)) {
    return reply_({ ok: false, error: 'bad_batch' }); // 束の id は GUID の形だけ
  }
  var cache = CacheService.getScriptCache();
  var lock = stepsLock_();
  if (!lock.tryLock(10000)) {
    return reply_({ ok: false, error: 'busy' });
  }
  try {
    var props = PropertiesService.getScriptProperties();
    var st = loadStepsState_(props);
    if (cache.get('s_' + batchId) || st.s.indexOf(batchId) >= 0) {
      return reply_({ ok: true, kind: 'steps', dup: true });
    }
    var today = Utilities.formatDate(new Date(Date.now() + 86400000), 'Asia/Tokyo', 'yyyy-MM-dd'); // 時計のずれの分 1 日ゆるす
    var oldest = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd');
    // 前の回にシートへ書けなかった行（p）は、ためている行にもどす。ためている間に期限をこえた行は、シートに出さずに捨てる
    var wait = freshSteps_(st.p.concat(st.w), oldest);
    var n = 0;
    rows.forEach(function (r) {
      var row = null;
      try {
        row = stepsRow_(r, today, oldest);
      } catch (e) {
        row = null; // 形のおかしい 1 行で束ごと止めない
      }
      if (row) {
        wait.push(row);
        n++;
      }
    });
    var write = [];
    if (wait.length >= STEPS_MIN) { // PLAY-STEPS-003（Codex A1 P1）: いつも 5 行たまってから（大きさで早く書き出さない）
      // 順番をまぜて、まとめて書く
      for (var i = wait.length - 1; i > 0; i--) {
        var j = Math.floor(Math.random() * (i + 1));
        var t = wait[i];
        wait[i] = wait[j];
        wait[j] = t;
      }
      write = wait;
      wait = [];
    }
    st.s.push(batchId);
    if (st.s.length > STEPS_SEEN_MAX) st.s = st.s.slice(st.s.length - STEPS_SEEN_MAX);
    // 1) 控えを 1 回で書きかえる（書く行は p に入れる＝まだシートに出ていない印）
    // 2) シートに書いて確定する  3) p を空にする。
    // 2 で失敗したら p がのこり、次の回にためている行へもどる（失わない）。3 だけ失敗したら、その行は次の回にもう 1 度書かれうる（まれ）
    // PLAY-STEPS-003（Codex A1 P1）: 長い行で 1 つのプロパティに入らない時も、分けて書いて p をのこす（行を失わない）
    saveStepsState_(props, { w: wait, s: st.s, p: write });
    cache.put('s_' + batchId, '1', 21600);
    if (write.length > 0) {
      var sh = stepsSheet_(true);
      var wide = write.some(function (x) { return x.length > STEPS_HEADER_BASE.length; });
      if (wide) stepsHeaderMore_(sh); // 新しい列のある行をはじめて書く時に、見出しを足す
      var width = wide || sh.getLastColumn() > STEPS_HEADER_BASE.length ? STEPS_HEADER.length : STEPS_HEADER_BASE.length;
      write = write.map(function (x) { return stepsPad_(x).slice(0, width); });
      var start = lastDataRow_(sh) + 1;
      var need = start + write.length - 1 - sh.getMaxRows();
      if (need > 0) sh.insertRowsAfter(sh.getMaxRows(), need);
      sh.getRange(start, 1, write.length, width).setValues(write);
      SpreadsheetApp.flush(); // ロックを外す前に書きこみを確定する
      saveStepsState_(props, { w: wait, s: st.s, p: [] });
    }
    return reply_({ ok: true, kind: 'steps', n: n, drop: rows.length - n });
  } finally {
    SpreadsheetApp.flush(); // 書いた・消した行を確定してからロックを外す（Codex A4 P2）
    lock.releaseLock();
  }
}

// 行動の記録の古い行（KEEP_DAYS 日より前の日）を消す。purgeOld から呼ぶ（1 日 1 回・日で切るので、KEEP_DAYS 日をこえて 1〜2 日のこることがある。トリガーが止まればもっと長くのこる）
function purgeOldSteps_() {
  var limit = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd');
  // ためている行（5 行にたりずシートに出ていない分）も同じ期限で捨てる
  var props = PropertiesService.getScriptProperties();
  var st = loadStepsState_(props);
  var kept = freshSteps_(st.p.concat(st.w), limit);
  if (kept.length !== st.w.length || st.p.length > 0) {
    saveStepsState_(props, { w: kept, s: st.s, p: [] });
  }
  var sh = stepsSheet_(false);
  if (!sh) return;
  var last = lastDataRow_(sh);
  if (last < 2) return;
  var col = sh.getRange(2, 1, last - 1, 1).getDisplayValues();
  // PLAY-STEPS-003（Codex A1 P2）: 6 列のままのシート（新しい列の行がまだ来ていない）では 6 列だけ消す（ない列をさすと失敗する）
  var width = Math.min(STEPS_HEADER.length, sh.getMaxColumns());
  for (var i = col.length - 1; i >= 0; i--) {
    if (col[i][0] && col[i][0].slice(0, 10) < limit) {
      var j = i;
      while (j - 1 >= 0 && col[j - 1][0] && col[j - 1][0].slice(0, 10) < limit) j--;
      sh.getRange(j + 2, 1, i - j + 1, width).deleteCells(SpreadsheetApp.Dimension.ROWS);
      i = j;
    }
  }
  SpreadsheetApp.flush();
}

// 同じ束の id が G 列にあるか（キャッシュが消えたあとの送り直しでも 2 回書かない）
function seen_(sh, batchId) {
  var last = lastDataRow_(sh);
  if (last < 2) return false;
  return sh.getRange(2, 7, last - 1, 1).createTextFinder(batchId).matchEntireCell(true).findNext() !== null;
}

// 削除の依頼の控え（UserId の SHA-256 → 依頼の時刻）。UserId そのものは残さない
function hashUid_(uid) {
  var bytes = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, 'playlog:' + uid);
  return Utilities.base64EncodeWebSafe(bytes).slice(0, 22);
}

var ERASED_PREFIX = 'ER_';

// 控えを { ハッシュ: 依頼の時刻 } の形で読む（1 人 1 つのプロパティ。9KB の上限にかからない）
function loadErased_() {
  var all = PropertiesService.getScriptProperties().getProperties();
  var out = {};
  Object.keys(all).forEach(function (k) {
    if (k.indexOf(ERASED_PREFIX) !== 0) return;
    // キーは「ER_ハッシュ」（前の版）か「ER_ハッシュ_依頼ごとの印」。ハッシュは 22 文字。同じ人はいちばん新しい時刻
    var h = k.slice(ERASED_PREFIX.length, ERASED_PREFIX.length + 22);
    if (!out[h] || out[h] < all[k]) out[h] = all[k];
  });
  return out;
}

// 依頼ごとに別のキーで残す（同じ人の依頼が同時に来ても、ほかの依頼の時刻を上書きしない。Codex A4 P3）。
// 読むときは同じ人のいちばん新しい時刻を使う（loadErased_）
function markErased_(uid, at) {
  PropertiesService.getScriptProperties().setProperty(ERASED_PREFIX + hashUid_(uid) + '_' + Utilities.getUuid().slice(0, 8), at);
}

// KEEP_DAYS 日より古い行を消す（毎日のトリガーから）。行はほぼ出た順に下へ足されるが、
// サーバーごとの送りの遅れで前後するので、1 行ずつ見て古い行だけを下から消す
function purgeOld() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(30000)) return;
  try {
    var limit = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
    // 削除の依頼の控えも KEEP_DAYS 日で消す（それより古い送り直しは来ない）
    var props = PropertiesService.getScriptProperties();
    var erased = loadErased_();
    // 古くなった控えのキーだけを消す（読んだあとに足された新しい依頼のキーは消さない。Codex A4 P3）
    var allProps = props.getProperties();
    Object.keys(allProps).forEach(function (k) {
      if (k.indexOf(ERASED_PREFIX) === 0 && allProps[k] < limit) props.deleteProperty(k);
    });
    var sh = getSheet_();
    var width = dataWidth_(sh); // 見出しがおかしいときはエラー（毎日のトリガーの失敗としてオーナーにメールが行く）
    var last = lastDataRow_(sh);
    if (last < 2) return;
    var col = sh.getRange(2, 2, last - 1, 1).getDisplayValues(); // 出た時刻
    for (var i = col.length - 1; i >= 0; i--) {
      if (col[i][0] && col[i][0] < limit) {
        // つづいた古い行はまとめて消す
        var j = i;
        while (j - 1 >= 0 && col[j - 1][0] && col[j - 1][0] < limit) j--;
        deleteDataRows_(sh, j + 2, i - j + 1, width);
        i = j;
      }
    }
    // 削除の依頼の控えにある人の、依頼より前に入った行が残っていたら消す（Webhook のときに見出しが
    // おかしくて消せなかった・Webhook が 1 回しか来なかった場合も、毎日ここで消し直す。Codex A2 P1）
    eraseByMarks_(sh, width, erased);
  } finally {
    SpreadsheetApp.flush(); // 消した行を確定してからロックを外す（Codex A4 P2）
    lock.releaseLock();
    // PLAY-STEPS-001: 行動の記録の古い行も消す。プレイの記録のロックを外したあとで・行動の記録だけのロックで・失敗しても止めない
    var lock2 = stepsLock_();
    if (lock2.tryLock(30000)) {
      try {
        purgeOldSteps_();
      } catch (e) {
        console.error('purgeOldSteps_ ' + e);
      } finally {
        lock2.releaseLock();
      }
    }
  }
}

// Roblox の Webhook（Creator Hub → Webhooks、URL は Secret と同じ「…/exec?k=合いことば」）。
// RightToErasureRequest: その UserId の行をすべて消す（Roblox の決まりで、外に置いた記録も消す）。SampleNotification: 何もしない。
function onRobloxWebhook_(data) {
  if (data.EventType === 'SampleNotification') {
    return reply_({ ok: true, sample: true });
  }
  if (data.EventType !== 'RightToErasureRequest') {
    return reply_({ ok: true, ignored: true });
  }
  var uid = String((data.EventPayload && data.EventPayload.UserId) || '');
  if (!/^\d{1,20}$/.test(uid)) {
    return reply_({ ok: false, error: 'bad_user' });
  }
  // 控えはロックを待たずに先に残す（毎日の消す処理がロックを長く持っていても、依頼を失わない。
  // 行はそのときに消せなくても、毎日の purgeOld が控えを見て消す。Codex A3 P1）
  markErased_(uid, Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss'));
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(20000)) {
    return reply_({ ok: true, erased: 0, later: true }); // 控えは残した。行は次の purgeOld で消える
  }
  try {
    var n = eraseUser_(uid);
    return reply_({ ok: true, erased: n });
  } finally {
    SpreadsheetApp.flush(); // 書いた・消した行を確定してからロックを外す（Codex A4 P2）
    lock.releaseLock();
  }
}

// 控え（{ ハッシュ: 依頼の時刻 }）にある人の、依頼の時刻より前に入った行を下から消す。消した行の数を返す
function eraseByMarks_(sh, width, erased) {
  if (Object.keys(erased).length === 0) return 0;
  var last = lastDataRow_(sh);
  if (last < 2) return 0;
  var vals = sh.getRange(2, 1, last - 1, 4).getDisplayValues(); // A 入った時刻・D UserId
  var hashOf = {}; // UserId ごとに 1 回だけハッシュを計算する
  var hit = function (i) {
    var uid = vals[i][3];
    if (!uid) return false;
    if (!(uid in hashOf)) hashOf[uid] = hashUid_(uid);
    var at = erased[hashOf[uid]];
    return !!at && vals[i][0] <= at;
  };
  var n = 0;
  for (var i = vals.length - 1; i >= 0; i--) {
    if (!hit(i)) continue;
    var j = i; // つづいた行はまとめて消す
    while (j - 1 >= 0 && hit(j - 1)) j--;
    deleteDataRows_(sh, j + 2, i - j + 1, width);
    n += i - j + 1;
    i = j;
  }
  return n;
}

// その UserId（D 列）の行をすべて下から消す。消した行の数を返す
function eraseUser_(uid) {
  var sh = getSheet_();
  var width = dataWidth_(sh); // 見出しがおかしいときはエラー（控えは先に残してあるので、あとから来る行は書かれない）
  var last = lastDataRow_(sh);
  if (last < 2) return 0;
  var col = sh.getRange(2, 4, last - 1, 1).getDisplayValues();
  var n = 0;
  for (var i = col.length - 1; i >= 0; i--) {
    if (col[i][0] === uid) {
      deleteDataRows_(sh, i + 2, 1, width);
      n++;
    }
  }
  return n;
}
