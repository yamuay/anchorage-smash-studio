// PLAY-LOG-001: ゲームのサーバーから届く「だれが・いつ遊んだか」をシート roblox_play_log に書く Apps Script。
// スプレッドシート「神々のセコンド管理用」の 拡張機能 → Apps Script に、このファイルの中身をそのまま貼る。
// 1. setup を 1 回実行（合いことばを作り、シートと見出しを用意する。許可の画面が出たら自分のアカウントで許可）。
//    実行ログに合いことばが出る。
// 2. デプロイ → 新しいデプロイ → 種類「ウェブアプリ」・次のユーザーとして実行「自分」・アクセスできるユーザー「全員」→ デプロイ。
//    出てきた URL の「/macros/s/」より後ろに「?k=合いことば」をつけたものを、Creator Hub の Secrets（PLAY_LOG_URL・ドメイン script.google.com）へ。
//    （showSecret を実行すると、その形の文字がログに出る）
// 決まり: 受けとるのは 入った時刻・出た時刻・秒・UserId・ユーザー名 だけ。形がちがう行は捨てる。
// 合いことばがちがう・同じ束が 2 回来たときは書かない。KEEP_DAYS 日より古い行は 1 日 1 回消す。

var SHEET_NAME = 'roblox_play_log';
var KEEP_DAYS = 180;
var HEADER = ['入った時刻（日本時間）', '出た時刻（日本時間）', '遊んだ時間（分）', 'Roblox UserId', 'ユーザー名', '記録した時刻'];
var TIME_RE = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/;

function setup() {
  var props = PropertiesService.getScriptProperties();
  var token = props.getProperty('TOKEN');
  if (!token) {
    token = Utilities.getUuid().replace(/-/g, '') + Utilities.getUuid().replace(/-/g, '');
    props.setProperty('TOKEN', token);
  }
  getSheet_();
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
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss.getSheetByName(SHEET_NAME);
  if (!sh) {
    sh = ss.insertSheet(SHEET_NAME);
  }
  if (sh.getLastRow() === 0) {
    sh.appendRow(HEADER);
    sh.setFrozenRows(1);
    // 時刻・ID・名前は文字のまま（日付や数に変えられないように。古い行を消すときに文字でくらべる）
    sh.getRange('A:B').setNumberFormat('@');
    sh.getRange('D:F').setNumberFormat('@');
  }
  return sh;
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
  if (!data || data.v !== 1 || typeof data.batch !== 'string' || !Array.isArray(data.rows) || data.rows.length > 100) {
    return reply_({ ok: false, error: 'bad_shape' });
  }
  var batchId = String(data.batch).slice(0, 64);
  var cache = CacheService.getScriptCache();
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(20000)) {
    return reply_({ ok: false, error: 'busy' });
  }
  try {
    if (cache.get('b_' + batchId)) {
      return reply_({ ok: true, dup: true }); // 送り直しの束。もう書いてある
    }
    var now = Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
    var out = [];
    data.rows.forEach(function (r) {
      if (!r) return;
      var joined = String(r.joined || '');
      var left = String(r.left || '');
      var sec = Number(r.seconds);
      var uid = String(r.userId || '');
      var name = String(r.name || '');
      if (!TIME_RE.test(joined) || !TIME_RE.test(left)) return;
      if (!isFinite(sec) || sec < 0 || sec > 86400 * 7) return;
      if (!/^-?\d{1,20}$/.test(uid)) return; // Studio のテストは負の ID
      if (!/^[A-Za-z0-9_]{1,20}$/.test(name)) return; // Roblox のユーザー名の形だけ（式としてよまれないように）
      out.push([joined, left, Math.round(sec / 6) / 10, uid, name, now]);
    });
    if (out.length > 0) {
      var sh = getSheet_();
      sh.getRange(sh.getLastRow() + 1, 1, out.length, HEADER.length).setValues(out);
    }
    cache.put('b_' + batchId, '1', 21600);
    purgeOld_();
    return reply_({ ok: true, n: out.length });
  } finally {
    lock.releaseLock();
  }
}

// KEEP_DAYS 日より古い行を消す（1 日 1 回まで）。行は入った順に下へ足されるので、上から古い
function purgeOld_() {
  var props = PropertiesService.getScriptProperties();
  var today = Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd');
  if (props.getProperty('PURGED') === today) return;
  props.setProperty('PURGED', today);
  var sh = getSheet_();
  var last = sh.getLastRow();
  if (last < 2) return;
  var limit = Utilities.formatDate(new Date(Date.now() - KEEP_DAYS * 86400000), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
  var col = sh.getRange(2, 2, last - 1, 1).getDisplayValues(); // 出た時刻
  var n = 0;
  while (n < col.length && col[n][0] && col[n][0] < limit) n++;
  if (n > 0) sh.deleteRows(2, n);
}
