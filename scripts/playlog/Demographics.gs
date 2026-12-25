// PLAY-LOG-006: Roblox の解析（Open Cloud の Analytics Query API）から、年代・性別・端末ごとの「1日に遊んだ人数」を
// 1 日 1 行でシート roblox_demographics に書く Apps Script。
// Roblox は 1 人ずつの年齢・性別をゲームに渡さないので、人数の合計だけを記録する（名前・UserId は受け取らない）。
//
// ゲームの記録を受け取る Code.gs とは別のプロジェクトにする（API キーを、外から呼べるウェブアプリと同じ場所に置かないため）。
// 1. https://script.new で新しいプロジェクトを作り、このファイルの中身を貼る。
// 2. プロジェクトの設定 → スクリプト プロパティ に 2 つ足す（リポジトリは公開なので、シートの ID とキーはコードに書かない）。
//    SHEET_ID … 記録するスプレッドシートの ID（URL の /d/ と /edit のあいだ）。
//    RBX_API_KEY … Creator Hub → Open Cloud → API キー で作ったキー（universe-analytics の universe.analytics:read だけ・対象はこのゲームだけ）。
// 3. setupDemographics を 1 回実行（許可の画面が出たら自分のアカウントで許可）。毎日の取得が登録され、すぐ 1 回取得する。

var DEMO_UNIVERSE_ID = '10777313547';
var DEMO_SHEET = 'roblox_demographics';
var DEMO_FIRST_DAY = '2026-11-23'; // 記録を始める日
var DEMO_REFETCH_DAYS = 7; // Roblox があとから数を直すことがあるので、直近の日は毎回取り直す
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
  pullDemographics();
}

function pullDemographics() {
  var sh = demoSheet_();
  var rowOf = demoRows_(sh);
  var today = demoDay_(new Date());
  // 抜けた日があれば、そこから取り直す（トリガーが止まっていた分も埋まる）
  var start = demoDay_(new Date(Date.now() - DEMO_REFETCH_DAYS * 86400000));
  for (var d = DEMO_FIRST_DAY; d < start; d = demoNext_(d)) {
    if (!rowOf[d]) { start = d; break; }
  }
  if (start < DEMO_FIRST_DAY) start = DEMO_FIRST_DAY;
  var total = demoQuery_(null, start, today)[''] || {};
  var by = {};
  ['AgeGroupV2', 'Gender', 'Platform'].forEach(function (dim) { by[dim] = demoQuery_(dim, start, today); });
  var rows = demoBuild_(total, by, Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss'));
  rows.forEach(function (r) {
    var at = rowOf[r[0]];
    if (at) sh.getRange(at, 1, 1, r.length).setValues([r]);
    else sh.appendRow(r);
  });
  console.log('demographics ' + rows.length + ' days');
}

// 1 日 1 行にする。total = { 日: 人数 }、by = { 軸: { 値: { 日: 人数 } } }
// 人数のない区分は 0。ただし年代・性別の合計が全体より少ない日は、Roblox が少人数の区分をかくした
// おそれがあるので、ない区分を 0 と決めつけず空のままにする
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
    return [day, total[day]].concat(cells).concat([now]);
  });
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
    s.dataPoints.forEach(function (p) { out[key][p.time.slice(0, 10)] = p.value; });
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

function demoSheet_() {
  var id = PropertiesService.getScriptProperties().getProperty('SHEET_ID');
  if (!id) throw new Error('スクリプト プロパティに SHEET_ID がありません');
  var ss = SpreadsheetApp.openById(id);
  var sh = ss.getSheetByName(DEMO_SHEET) || ss.insertSheet(DEMO_SHEET);
  if (sh.getLastRow() === 0) {
    sh.appendRow(DEMO_HEADER);
    sh.setFrozenRows(1);
  }
  return sh;
}

function demoRows_(sh) {
  var last = sh.getLastRow();
  var out = {};
  if (last < 2) return out;
  sh.getRange(2, 1, last - 1, 1).getDisplayValues().forEach(function (r, i) {
    if (/^\d{4}-\d{2}-\d{2}$/.test(r[0])) out[r[0]] = i + 2;
  });
  return out;
}

function demoDay_(d) { return Utilities.formatDate(d, 'UTC', 'yyyy-MM-dd'); }
function demoNext_(day) { return demoDay_(new Date(Date.parse(day + 'T00:00:00Z') + 86400000)); }
