// PLAY-LOG-006: Roblox の解析（Open Cloud の Analytics Query API）から、年代・性別・端末ごとの「1日に遊んだ人数」を
// 1 日 1 行でシート roblox_demographics に書く Apps Script。
// Roblox は 1 人ずつの年齢・性別をゲームに渡さないので、人数の合計だけを記録する（名前・UserId は受け取らない）。
//
// ゲームの記録を受け取る Code.gs とは別のプロジェクトにする（API キーを、外から呼べるウェブアプリと同じ場所に置かないため）。
// 1. https://script.new で新しいプロジェクトを作り、このファイルの中身を貼る。
// 2. プロジェクトの設定 → スクリプト プロパティ に 2 つ足す（リポジトリは公開なので、シートの ID とキーはコードに書かない）。
//    SHEET_ID … 記録するスプレッドシートの ID（URL の /d/ と /edit のあいだ）。
//    RBX_API_KEY … Creator Hub → Open Cloud → API キー で作ったキー（universe-analytics の universe.analytics:read だけ・対象はこのゲームだけ）。
// 3. setupDemographics を 1 回実行（許可の画面が出たら自分のアカウントで許可）。毎日の取得が登録され、
//    記録を始める日からの全部の日を取り直す（前に入れた行も、下の「少ない人数をかくす」決まりで書き直す）。
//
// 少ない人数をかくす（Codex A1 P1）: 同じブックの roblox_play_log には 1 人ずつの入った時刻がある。遊んだ人が少ない日に
// 年代・性別の人数があると、その日に来た子の年代・性別が分かってしまう。そこで
//   ・その日の遊んだ人数が DEMO_MIN_COUNT 人より少ない日は、内わけを全部空にする（人数の合計だけ残す）。
//   ・1 つの区分の人数がその日の人数と同じ（全員が同じ区分）なら、その軸の内わけを全部空にする。
//   ・1〜(DEMO_MIN_COUNT-1) 人の区分は空にする。1 つの軸で空にした区分が 1 つだけなら、合計から引き算で分かるので、
//     いちばん少ない残りの区分も空にする。
// 年齢・性別を 1 人ずつ推測する処理はない。

var DEMO_UNIVERSE_ID = '10777313547';
var DEMO_SHEET = 'roblox_demographics';
var DEMO_FIRST_DAY = '2026-11-23'; // 記録を始める日
var DEMO_REFETCH_DAYS = 7; // Roblox があとから数を直すことがあるので、直近の日は毎回取り直す
var DEMO_MAX_DAYS = 90; // 1 回に取る日数の上限（取りこぼしの日が多いときは次の回につづける）
var DEMO_MIN_COUNT = 5; // これより少ない人数は内わけを出さない（上の「少ない人数をかくす」）
var DEMO_API = 'https://apis.roblox.com/analytics-query-api/';

// [API の軸, API の値, 見出し]
var DEMO_COLS = [
  ['AgeGroupV2', 'AgeUnder9', '9歳未満'],
  ['AgeGroupV2', 'Age9AndOverToUnder13', '9〜12歳'],
  ['AgeGroupV2', 'Age13AndOverToUnder16', '13〜15歳'],
  ['AgeGroupV2', 'Age16AndOverToUnder18', '16〜17歳'],
  ['AgeGroupV2', 'Age13AndOverToUnder18', '13〜17歳（細かい区分なし）'],
  ['AgeGroupV2', 'Age18AndOverToUnder21', '18〜20歳'],
  ['AgeGroupV2', 'Age21OrOver', '21歳以上'],
  ['AgeGroupV2', 'Age18OrOver', '18歳以上（細かい区分なし）'],
  ['AgeGroupV2', 'AgeUnchecked', '年齢未確認'],
  ['AgeGroupV2', 'Unknown', '年代不明'],
  ['Gender', 'Male', '男性'],
  ['Gender', 'Female', '女性'],
  ['Gender', 'Unknown', '性別不明'],
  ['Platform', 'Phone', 'スマホ'],
  ['Platform', 'Tablet', 'タブレット'],
  ['Platform', 'Computer', 'パソコン'],
  ['Platform', 'Console', 'ゲーム機'],
  ['Platform', 'VR', 'VR'],
  ['Platform', 'TV', 'テレビ'],
  ['Platform', 'Web', 'ウェブ']
];
var DEMO_HEADER = ['日（世界標準時）', '遊んだ人数'].concat(DEMO_COLS.map(function (c) { return c[2]; })).concat(['取得した時刻（日本時間）']);

function setupDemographics() {
  var has = ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'pullDemographics'; });
  if (!has) {
    ScriptApp.newTrigger('pullDemographics').timeBased().everyDays(1).atHour(11).inTimezone('Asia/Tokyo').create();
  }
  pullDemographics_(true);
}

function pullDemographics() {
  pullDemographics_(false);
}

// all = true なら、記録を始める日から全部取り直す（DEMO_MAX_DAYS 日ずつ）
function pullDemographics_(all) {
  var today = demoDay_(new Date());
  var recent = demoDay_(new Date(Date.now() - DEMO_REFETCH_DAYS * 86400000));
  var start;
  if (all) {
    start = DEMO_FIRST_DAY;
  } else {
    // 抜けた日があれば、そこから取り直す（トリガーが止まっていた分も埋まる）。
    // タブを作る・見出しを入れるのもロックの中で（2 つの回が同時に動いても見出しが 2 行にならないように）
    var rowOf0 = demoLocked_(function () { return demoRows_(demoSheet_()); });
    start = recent;
    for (var d = DEMO_FIRST_DAY; d < recent; d = demoNext_(d)) {
      if (!rowOf0[d]) { start = d; break; }
    }
  }
  if (start < DEMO_FIRST_DAY) start = DEMO_FIRST_DAY;
  while (start < today) {
    var end = demoAddDays_(start, DEMO_MAX_DAYS);
    if (end > today) end = today;
    pullRange_(start, end, recent);
    if (!all) break; // 毎日の回は 1 区切りだけ（のこりは次の日につづける）
    start = end;
  }
}

// [start, end) の日を取って書く。recent より前で Roblox が数を返さなかった日は、空の行を書いて
// 「取り終えた日」にする（遊んだ人が 0 人の日や、出さない日を毎回取り直しつづけないように）
function pullRange_(start, end, recent) {
  var total = demoQuery_(null, start, end)[''] || {};
  var by = {};
  ['AgeGroupV2', 'Gender', 'Platform'].forEach(function (dim) { by[dim] = demoQuery_(dim, start, end); });
  var now = Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
  var rows = demoBuild_(total, by, now);
  // Roblox が数を返さなかった日は、人数も内わけも空の行にする（前に書いた内わけを残さない。
  // 直近の日は次の回でまた取り直し、それより前の日はこれで取り終える。Codex A2 P1・A1 P2）
  for (var d = start; d < end; d = demoNext_(d)) {
    if (total[d] === undefined) rows.push([d, ''].concat(DEMO_COLS.map(function () { return ''; })).concat([now]));
  }
  // 書くあいだはロック（手で動かした回とトリガーの回が重なっても、同じ日を 2 行にしない）
  demoLocked_(function () {
    var sh = demoSheet_();
    var dups = demoDupRows_(sh); // 同じ日が 2 行以上あれば、あとの行を消して 1 行にする（Codex A2 P1）
    for (var k = dups.length - 1; k >= 0; k--) sh.deleteRow(dups[k]);
    var rowOf = demoRows_(sh); // ロックの中で読み直す
    rows.forEach(function (r) {
      var at = rowOf[r[0]];
      if (!at) {
        at = Math.max(sh.getLastRow(), 1) + 1;
        rowOf[r[0]] = at;
      }
      sh.getRange(at, 1).setNumberFormat('@');
      sh.getRange(at, 1, 1, r.length).setValues([r]);
    });
    SpreadsheetApp.flush();
  });
  console.log('demographics ' + start + '..' + end + ' ' + rows.length + ' rows');
}

// 1 日 1 行にする。total = { 日: 人数 }、by = { 軸: { 値: { 日: 人数 } } }
// 人数のない区分は 0。ただし年代・性別の合計が全体より少ない日は、Roblox が少人数の区分をかくした
// おそれがあるので、ない区分を 0 と決めつけず空のままにする。そのあと少ない人数をかくす（demoHide_）
function demoBuild_(total, by, now) {
  return Object.keys(total).sort().map(function (day) {
    var sum = { AgeGroupV2: 0, Gender: 0 };
    Object.keys(sum).forEach(function (dim) {
      Object.keys(by[dim] || {}).forEach(function (v) { sum[dim] += by[dim][v][day] || 0; });
    });
    var cells = DEMO_COLS.map(function (c) {
      var s = (by[c[0]] || {})[c[1]];
      if (s && s[day] !== undefined) return s[day];
      return sum[c[0]] !== undefined && sum[c[0]] < total[day] ? '' : 0;
    });
    return [day, total[day]].concat(demoHide_(total[day], cells)).concat([now]);
  });
}

// 少ない人数をかくす（ファイルの先頭の説明）。cells は DEMO_COLS の順
function demoHide_(total, cells) {
  var out = cells.slice();
  if (!(typeof total === 'number' && total >= DEMO_MIN_COUNT)) {
    return out.map(function () { return ''; });
  }
  ['AgeGroupV2', 'Gender', 'Platform'].forEach(function (dim) {
    var idx = [];
    DEMO_COLS.forEach(function (c, i) { if (c[0] === dim) idx.push(i); });
    // 全員が同じ区分なら、その軸は全部空（だれの区分か分かってしまう。Codex A2 P1）
    if (idx.some(function (i) { return out[i] === total; })) {
      idx.forEach(function (i) { out[i] = ''; });
      return;
    }
    var hidden = 0;
    idx.forEach(function (i) {
      if (typeof out[i] === 'number' && out[i] > 0 && out[i] < DEMO_MIN_COUNT) {
        out[i] = '';
        hidden++;
      }
    });
    if (hidden === 1) {
      // 1 つだけだと合計から引き算で分かるので、いちばん少ない残りの区分もかくす
      var min = -1;
      idx.forEach(function (i) {
        if (typeof out[i] === 'number' && out[i] > 0 && (min < 0 || out[i] < out[min])) min = i;
      });
      if (min >= 0) out[min] = '';
    }
  });
  return out;
}

// { 値: { 日: 人数 } } を返す（区分なしのときの値は ''）
function demoQuery_(dim, start, end) {
  var body = { metric: 'DailyActiveUsers', granularity: 'OneDay', startTime: start + 'T00:00:00Z', endTime: end + 'T00:00:00Z' };
  if (dim) body.breakdown = [dim];
  var res = demoFetch_('v1/universes/' + DEMO_UNIVERSE_ID + '/metrics', body);
  for (var i = 0; i < 10 && !res.done; i++) {
    Utilities.sleep(2000);
    res = demoFetch_(res.path, null);
  }
  if (!res.done || res.error || !res.response) {
    throw new Error('Roblox の解析を読めません: ' + (res.error ? res.error.code : 'timeout'));
  }
  var out = {};
  (res.response.values || []).forEach(function (s) {
    var key = s.breakdowns && s.breakdowns.length ? s.breakdowns[0].value : '';
    out[key] = {};
    s.dataPoints.forEach(function (p) {
      var day = p.time.slice(0, 10);
      if (day >= start && day < end) out[key][day] = p.value; // たのんだ範囲の日だけ
    });
  });
  return out;
}

function demoFetch_(path, body) {
  var key = PropertiesService.getScriptProperties().getProperty('RBX_API_KEY');
  if (!key) throw new Error('スクリプト プロパティに RBX_API_KEY がありません');
  var opt = { method: body ? 'post' : 'get', headers: { 'x-api-key': key }, muteHttpExceptions: true };
  if (body) {
    opt.contentType = 'application/json';
    opt.payload = JSON.stringify(body);
  }
  var r = UrlFetchApp.fetch(DEMO_API + path, opt);
  var code = r.getResponseCode();
  if (code !== 200 && code !== 202) throw new Error('Roblox の解析の応答 HTTP ' + code); // キーや本文は出さない
  return JSON.parse(r.getContentText());
}

// 見出しがちがうタブ（別の表など）には書かない（Codex A1 P2）
function demoSheet_() {
  var id = PropertiesService.getScriptProperties().getProperty('SHEET_ID');
  if (!id) throw new Error('スクリプト プロパティに SHEET_ID がありません');
  var ss = SpreadsheetApp.openById(id);
  var sh = ss.getSheetByName(DEMO_SHEET) || ss.insertSheet(DEMO_SHEET);
  if (sh.getLastRow() === 0) {
    sh.appendRow(DEMO_HEADER);
    sh.setFrozenRows(1);
    sh.getRange('A:A').setNumberFormat('@'); // 日は文字のまま（日付に変えられないように）
  } else {
    var got = sh.getRange(1, 1, 1, DEMO_HEADER.length).getDisplayValues()[0];
    if (got.join('\u0001') !== DEMO_HEADER.join('\u0001')) {
      throw new Error(DEMO_SHEET + ' の 1 行目の見出しがちがうので書きません');
    }
  }
  return sh;
}

// スクリプトのロックの中で f を動かす
function demoLocked_(f) {
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try {
    return f();
  } finally {
    lock.releaseLock();
  }
}

// 同じ日の 2 行目より後の行の番号（小さい順）
function demoDupRows_(sh) {
  var last = sh.getLastRow();
  if (last < 2) return [];
  var tz = sh.getParent().getSpreadsheetTimeZone();
  var seen = {};
  var out = [];
  sh.getRange(2, 1, last - 1, 1).getValues().forEach(function (r, i) {
    var s = demoKey_(r[0], tz);
    if (!s) return;
    if (seen[s]) out.push(i + 2);
    else seen[s] = true;
  });
  return out;
}

function demoKey_(v, tz) {
  var s = v instanceof Date ? Utilities.formatDate(v, tz, 'yyyy-MM-dd') : String(v).trim().replace(/\//g, '-');
  return /^\d{4}-\d{2}-\d{2}$/.test(s) ? s : '';
}

// { 'yyyy-MM-dd': 行 }。A 列が日付の値になっていても、シートのタイムゾーンで文字にしてくらべる（Codex A1 P1）
function demoRows_(sh) {
  var last = sh.getLastRow();
  var out = {};
  if (last < 2) return out;
  var tz = sh.getParent().getSpreadsheetTimeZone();
  sh.getRange(2, 1, last - 1, 1).getValues().forEach(function (r, i) {
    var s = demoKey_(r[0], tz);
    if (s && !out[s]) out[s] = i + 2;
  });
  return out;
}

function demoDay_(d) { return Utilities.formatDate(d, 'UTC', 'yyyy-MM-dd'); }
function demoAddDays_(day, n) { return demoDay_(new Date(Date.parse(day + 'T00:00:00Z') + n * 86400000)); }
function demoNext_(day) { return demoAddDays_(day, 1); }
