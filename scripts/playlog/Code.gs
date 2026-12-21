// PLAY-LOG-001: ゲームのサーバーから届く「だれが・いつ遊んだか」をシート roblox_play_log に書く Apps Script。
// スプレッドシート「神々のセコンド管理用」の 拡張機能 → Apps Script に、このファイルの中身をそのまま貼る。
// 1. setup を 1 回実行（合いことばを作り、シートと見出しを用意し、スプレッドシートの ID と毎日の消去のトリガーを登録する。
//    許可の画面が出たら自分のアカウントで許可）。
//    実行ログに合いことばが出る。
// 2. デプロイ → 新しいデプロイ → 種類「ウェブアプリ」・次のユーザーとして実行「自分」・アクセスできるユーザー「全員」→ デプロイ。
//    出てきた URL の「/macros/s/」より後ろに「?k=合いことば」をつけたものを、Creator Hub の Secrets（PLAY_LOG_URL・ドメイン script.google.com）へ。
//    （showSecret を実行すると、その形の文字がログに出る）
// 決まり: 受けとるのは 入った時刻・出た時刻・秒・UserId・ユーザー名・国と地域（2 文字の符号・H 列。PLAY-LOG-002）だけ。
// 形がちがう行は捨てる（国の符号の形がちがうときは空にする）。
// Roblox の「削除の権利（Right to Erasure）」の Webhook（同じ URL・同じ合いことば）が来たら、その UserId の行をすべて消す。
// 消したあとで、ゲームのサーバーの送り直しの束が遅れて届いても、依頼より前の行は書かない
// （UserId のハッシュと依頼の時刻だけを、1 人 1 つの Script Property「ER_ハッシュ」に KEEP_DAYS 日だけ残す。
//  1 つのプロパティは 9KB までなので、まとめず 1 人ずつ分ける）。
// すでにあるシートに H 列の見出しが無ければ、次に書くときに足す。
// 合いことばがちがう・同じ束が 2 回来たときは書かない（束の id を G 列に残してくらべる）。
// KEEP_DAYS 日より古い行は毎日のトリガー（purgeOld）で消す（記録が来ない日も消える）。
// Web アプリの中では getActiveSpreadsheet が使えないので、setup で保存した ID で開く。
// 書く行は「A 列（入った時刻）の最後のデータの次」。I 列より右に式（ARRAYFORMULA など）や表を足しても、
// sh.getLastRow() はそれをふくめて数えるので使わない（2026-12-13、1000 行目より下に飛んだ不具合）。
// 書く・消すのは A〜H 列だけ。I 列より右はさわらない（行ごと消さず、A〜H のセルだけ消して上へ詰める）。

var SHEET_NAME = 'roblox_play_log';
var KEEP_DAYS = 180;
var HEADER = ['入った時刻（日本時間）', '出た時刻（日本時間）', '遊んだ時間（分）', 'Roblox UserId', 'ユーザー名', '記録した時刻', '束の id', '国・地域'];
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
    sh.appendRow(HEADER);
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

// A 列の最後のデータの行（見出しだけなら 1）。I 列より右の式や表は数えない
function lastDataRow_(sh) {
  var max = sh.getMaxRows();
  var bottom = sh.getRange(max, 1);
  if (bottom.getDisplayValue() !== '') return max;
  return bottom.getNextDataCell(SpreadsheetApp.Direction.UP).getRow();
}

// A〜H 列のその行だけを消して下を上へ詰める（I 列より右の式や表は動かさない）
function deleteDataRows_(sh, row, n) {
  sh.getRange(row, 1, n, HEADER.length).deleteCells(SpreadsheetApp.Dimension.ROWS);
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
      out.push([joined, left, Math.round(sec / 6) / 10, uid, name, now, batchId, country]);
    });
    if (out.length > 0) {
      var start = lastDataRow_(sh) + 1;
      var need = start + out.length - 1 - sh.getMaxRows();
      if (need > 0) sh.insertRowsAfter(sh.getMaxRows(), need); // シートの行が足りなければ足す
      sh.getRange(start, 1, out.length, HEADER.length).setValues(out);
    }
    cache.put('b_' + batchId, '1', 21600);
    return reply_({ ok: true, n: out.length });
  } finally {
    lock.releaseLock();
  }
}

// PLAY-STEPS-001: 1 回の遊びの行動のまとめ（名前・UserId・国なし）をシート roblox_play_steps に書く。
// オーナー 2026-12-21「行動の記録を、名前と ID なしで自分のシートにも残してよいですか」→「シートにも残す」。
// 列: 日と時間帯（6 時間ごと）・遊んだ秒・はじめての人か・出た時にしていた事・した事（英字:秒 をカンマで）・place の版・束の id。
// 記録した時刻は書かない（プレイの記録の「記録した時刻」と合わせて、同じ回だと分かってしまうため）。
// 形がちがう行は捨てる。同じ束は 2 回書かない。KEEP_DAYS 日より古い行は purgeOld で消す。roblox_play_log とは つなげない。
// 返事には kind: 'steps' を入れる（ゲーム側は、これがない返事＝古い版の受け口 を「届いていない」とあつかう）
var STEPS_SHEET = 'roblox_play_steps';
var STEPS_HEADER = ['日と時間帯（日本時間・6 時間ごと）', '遊んだ秒', 'はじめての人か', '出た時にしていた事', 'した事（英字:入ってからの秒）', 'place の版', '束の id'];
var STEPS_ID_COL = 7;

function stepsSheet_(create) {
  var id = PropertiesService.getScriptProperties().getProperty('SHEET_ID');
  var ss = id ? SpreadsheetApp.openById(id) : SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss.getSheetByName(STEPS_SHEET);
  if (!sh) {
    if (!create) return null;
    sh = ss.insertSheet(STEPS_SHEET);
  }
  if (create && sh.getLastRow() === 0) {
    sh.appendRow(STEPS_HEADER);
    sh.setFrozenRows(1);
    sh.getRange('A:A').setNumberFormat('@');
    sh.getRange('C:E').setNumberFormat('@');
    sh.getRange('G:G').setNumberFormat('@');
  }
  return sh;
}

// 行 1 つを確かめて、シートに書く形にする。形がちがえば null
function stepsRow_(r, batchId, today, oldest) {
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
  if (r.steps !== '' && !/^[A-Za-z][A-Za-z0-9]{0,15}:\d{1,5}(,[A-Za-z][A-Za-z0-9]{0,15}:\d{1,5}){0,39}$/.test(r.steps)) return null; // 英字:数 だけ（式としてよまれない）
  var ver = (typeof r.ver === 'number' && isFinite(r.ver) && r.ver >= 0 && r.ver <= 1000000) ? Math.round(r.ver) : 0;
  return [r.hour, sec, r['new'], r.last, r.steps, ver, batchId];
}

function onSteps_(rows, batchId) {
  if (!/^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$/.test(batchId)) {
    return reply_({ ok: false, error: 'bad_batch' }); // 束の id は GUID の形だけ（式としてよまれる字を入れない）
  }
  var cache = CacheService.getScriptCache();
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(20000)) {
    return reply_({ ok: false, error: 'busy' });
  }
  try {
    var sh = stepsSheet_(true);
    var last = lastDataRow_(sh);
    if (cache.get('s_' + batchId) || (last >= 2 && sh.getRange(2, STEPS_ID_COL, last - 1, 1).createTextFinder(batchId).matchEntireCell(true).findNext() !== null)) {
      return reply_({ ok: true, kind: 'steps', dup: true });
    }
    var today = Utilities.formatDate(new Date(Date.now() + 86400000), 'Asia/Tokyo', 'yyyy-MM-dd'); // 時計のずれの分 1 日ゆるす
    var oldest = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd');
    var out = [];
    rows.forEach(function (r) {
      var row = null;
      try {
        row = stepsRow_(r, batchId, today, oldest);
      } catch (e) {
        row = null; // 形のおかしい 1 行で束ごと止めない
      }
      if (row) out.push(row);
    });
    if (out.length > 0) {
      var start = last + 1;
      var need = start + out.length - 1 - sh.getMaxRows();
      if (need > 0) sh.insertRowsAfter(sh.getMaxRows(), need);
      sh.getRange(start, 1, out.length, STEPS_HEADER.length).setValues(out);
      SpreadsheetApp.flush(); // ロックを外す前に書きこみを確定する
    }
    cache.put('s_' + batchId, '1', 21600);
    return reply_({ ok: true, kind: 'steps', n: out.length });
  } finally {
    lock.releaseLock();
  }
}

// 行動の記録の古い行（KEEP_DAYS 日より前の日）を消す。purgeOld から呼ぶ（1 日 1 回なので、長くて KEEP_DAYS + 1 日のこる）
function purgeOldSteps_() {
  var limit = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd');
  var sh = stepsSheet_(false);
  if (!sh) return;
  var last = lastDataRow_(sh);
  if (last < 2) return;
  var col = sh.getRange(2, 1, last - 1, 1).getDisplayValues();
  for (var i = col.length - 1; i >= 0; i--) {
    if (col[i][0] && col[i][0].slice(0, 10) < limit) {
      var j = i;
      while (j - 1 >= 0 && col[j - 1][0] && col[j - 1][0].slice(0, 10) < limit) j--;
      sh.getRange(j + 2, 1, i - j + 1, STEPS_HEADER.length).deleteCells(SpreadsheetApp.Dimension.ROWS);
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
    if (k.indexOf(ERASED_PREFIX) === 0) out[k.slice(ERASED_PREFIX.length)] = all[k];
  });
  return out;
}

function markErased_(uid, at) {
  PropertiesService.getScriptProperties().setProperty(ERASED_PREFIX + hashUid_(uid), at);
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
    Object.keys(erased).forEach(function (h) { if (erased[h] < limit) props.deleteProperty(ERASED_PREFIX + h); });
    purgeOldSteps_(); // PLAY-STEPS-001
    var sh = getSheet_();
    var last = lastDataRow_(sh);
    if (last < 2) return;
    var col = sh.getRange(2, 2, last - 1, 1).getDisplayValues(); // 出た時刻
    for (var i = col.length - 1; i >= 0; i--) {
      if (col[i][0] && col[i][0] < limit) {
        // つづいた古い行はまとめて消す
        var j = i;
        while (j - 1 >= 0 && col[j - 1][0] && col[j - 1][0] < limit) j--;
        deleteDataRows_(sh, j + 2, i - j + 1);
        i = j;
      }
    }
  } finally {
    lock.releaseLock();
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
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(20000)) {
    return reply_({ ok: false, error: 'busy' });
  }
  try {
    // 先に控えを残してから行を消す（控えが残らずに行だけ消えることがないように）
    markErased_(uid, Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss'));
    var n = eraseUser_(uid);
    return reply_({ ok: true, erased: n });
  } finally {
    lock.releaseLock();
  }
}

// その UserId（D 列）の行をすべて下から消す。消した行の数を返す
function eraseUser_(uid) {
  var sh = getSheet_();
  var last = lastDataRow_(sh);
  if (last < 2) return 0;
  var col = sh.getRange(2, 4, last - 1, 1).getDisplayValues();
  var n = 0;
  for (var i = col.length - 1; i >= 0; i--) {
    if (col[i][0] === uid) {
      deleteDataRows_(sh, i + 2, 1);
      n++;
    }
  }
  return n;
}
