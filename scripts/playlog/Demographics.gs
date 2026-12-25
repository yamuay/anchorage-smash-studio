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
//    とちゅうで止まったら毎日の回がつづける。終わったかは demoStatus を実行すると実行ログに出る。
//
// 少ない人数をかくす（Codex A1 P1）: 同じブックの roblox_play_log には 1 人ずつの入った時刻がある。遊んだ人が少ない日に
// 年代・性別の人数があると、その日に来た子の年代・性別が分かってしまう。そこで
//   ・その日の遊んだ人数が DEMO_MIN_COUNT 人より少ない日は、内わけを全部空にする（人数の合計だけ残す）。
//   ・1 つの区分の人数がその日の人数と同じ（全員が同じ区分）なら、その軸の内わけを全部空にする。
//   ・Roblox が少人数の区分をかくして、返った人数の合計がその日の人数より少ない軸と、この表にない区分に
//     人数がある軸も、全部空にする。
//   ・内わけは数が落ち着いた日（直近 7 日より前）に 1 回だけ書く（くわしくは pullRange_ の説明）。
//   ・1〜(DEMO_MIN_COUNT-1) 人の区分が 1 つでもある軸は、全部空にする（一部だけ空にすると、残りと 0 の区分から
//     空の区分の人数が決まってしまうことがあるため）。
// 年齢・性別を 1 人ずつ推測する処理はない。

var DEMO_UNIVERSE_ID = '10777313547';
var DEMO_SHEET = 'roblox_demographics';
var DEMO_FIRST_DAY = '2026-11-23'; // 記録を始める日
var DEMO_REFETCH_DAYS = 7; // Roblox があとから数を直すことがあるので、直近の日は毎回取り直す
var DEMO_MAX_DAYS = 90; // 1 回に取る日数の上限（取りこぼしの日が多いときは次の回につづける）
var DEMO_MIN_COUNT = 5; // これより少ない人数は内わけを出さない（上の「少ない人数をかくす」）
var DEMO_API = 'https://apis.roblox.com/analytics-query-api/';
var DEMO_FULL_KEY = 'DEMO_FULL_NEXT'; // 全部の日の取り直しのつぎの日（とちゅうのときだけある）
var DEMO_TIME_MS = 4 * 60 * 1000; // 1 回の実行で取り直しをつづける時間の上限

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
  // 全部の日の取り直しの進みをプロパティに残す（時間切れ・ほかの回と重なってとちゅうで止まっても、
  // 毎日の回がつづきから取り直す。Codex A4 P2）
  PropertiesService.getScriptProperties().setProperty(DEMO_FULL_KEY, DEMO_FIRST_DAY);
  pullDemographics_();
}

// 全部の日の取り直しが終わったか（実行ログに出す）
function demoStatus() {
  var next = PropertiesService.getScriptProperties().getProperty(DEMO_FULL_KEY);
  console.log(next ? '全部の日の取り直しはまだとちゅう（つぎは ' + next + ' から）' : '全部の日の取り直しは終わっています');
}

function pullDemographics() {
  pullDemographics_();
}

// 1 回の取得（読む・Roblox に聞く・書く）を全部 1 つのスクリプトのロックの中で行う。手で動かした回とトリガーの回が
// 重なったら、あとから来た回は何もしない。こうすると、先に聞いた古い数があとから書かれて新しい数を戻すことがない（Codex A3 P1）。
// 順番: まず直近の日を必ず取り直す（Codex A3 P2）。つぎに、全部の日の取り直しのとちゅうなら、そのつづきを
// DEMO_MAX_DAYS 日ずつ（区切りごとに進みを残す）。そうでなければ、抜けた日をいちばん古い日から DEMO_MAX_DAYS 日まで埋める。
// 1 回の実行は DEMO_TIME_MS までで切り上げ、のこりは次の回につづける（Apps Script の 6 分の上限の前に止める）
function pullDemographics_() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(10000)) {
    console.log('demographics: ほかの回が動いているので今回は何もしない（のこりは次の回につづく）');
    return;
  }
  var t0 = Date.now();
  try {
    var props = PropertiesService.getScriptProperties();
    var today = demoDay_(new Date());
    var recent = demoDay_(new Date(Date.now() - DEMO_REFETCH_DAYS * 86400000));
    if (recent < DEMO_FIRST_DAY) recent = DEMO_FIRST_DAY;
    if (recent < today) pullRange_(recent, today, recent);
    var next = props.getProperty(DEMO_FULL_KEY);
    if (next) {
      while (next && Date.now() - t0 < DEMO_TIME_MS) {
        if (next >= recent) {
          props.deleteProperty(DEMO_FULL_KEY);
          next = null;
          break;
        }
        var end = demoMin_(demoAddDays_(next, DEMO_MAX_DAYS), recent);
        pullRange_(next, end, recent);
        props.setProperty(DEMO_FULL_KEY, end); // 書きこみを確定してから進める
        next = end;
      }
      if (next && next >= recent) {
        props.deleteProperty(DEMO_FULL_KEY);
        next = null;
      }
      demoStatus();
      return;
    }
    // 行がない日と、まだ「（確定）」のない日（毎日の回が止まって確定しそこねた日・オーナーが印を消した日）を取り直す（Codex A7 P2）
    var sh0 = demoSheet_();
    var rowOf = demoRows_(sh0);
    var fin = demoFinalDays_(sh0);
    for (var d = DEMO_FIRST_DAY; d < recent; d = demoNext_(d)) {
      if (!rowOf[d] || !fin[d]) {
        pullRange_(d, demoMin_(demoAddDays_(d, DEMO_MAX_DAYS), recent), recent);
        break;
      }
    }
  } finally {
    lock.releaseLock();
  }
}

function demoMin_(a, b) { return a < b ? a : b; }

// [start, end) の日を取って書く（ロックは呼ぶ側がとる）。Roblox が数を返さなかった日は、人数も内わけも空の行にする
// （前に書いた内わけを残さない。Codex A2 P1・A1 P2）。
// 内わけは日ごとに 1 回だけ書く（Codex A6 P2）: Roblox はあとから数を直すので、同じ日の内わけを何度も書き直すと、
// 前後の差（例 男 5→6）と 1 人ずつの記録から、あとから足された子の区分が分かってしまう。そこで
//   ・recent より新しい日（まだ数が直る日）は、人数の合計だけ書き、内わけは空のまま。
//   ・recent より前の日ではじめて書くときに内わけを書き、最後の列に DEMO_FINAL の印をつける。
//   ・印のある行は、内わけの数を変えない（空にすることだけはする）。数をまちがって直したいときは、
//     オーナーがその行の最後の列の印を消してから pullDemographics を実行する（その差が見えることを承知の上で）。
var DEMO_FINAL = '（確定）';
function pullRange_(start, end, recent) {
  var total = demoQuery_(null, start, end)[''] || {};
  var by = {};
  ['AgeGroupV2', 'Gender', 'Platform'].forEach(function (dim) { by[dim] = demoQuery_(dim, start, end); });
  var now = Utilities.formatDate(new Date(), 'Asia/Tokyo', 'yyyy-MM-dd HH:mm:ss');
  var rows = demoBuild_(total, by, now);
  for (var d = start; d < end; d = demoNext_(d)) {
    if (total[d] === undefined) rows.push([d, ''].concat(DEMO_COLS.map(function () { return ''; })).concat([now]));
  }
  var sh = demoSheet_();
  var dups = demoDupRows_(sh); // 同じ日が 2 行以上あれば、あとの行を消して 1 行にする（Codex A2 P1）
  for (var k = dups.length - 1; k >= 0; k--) sh.deleteRow(dups[k]);
  var rowOf = demoRows_(sh);
  var n = DEMO_HEADER.length;
  rows.forEach(function (r) {
    var at = rowOf[r[0]];
    var old = at ? sh.getRange(at, 1, 1, n).getValues()[0] : null;
    if (!at) {
      at = Math.max(sh.getLastRow(), 1) + 1;
      rowOf[r[0]] = at;
    }
    sh.getRange(at, 1).setNumberFormat('@');
    sh.getRange(at, 1, 1, n).setValues([demoFinalRow_(r, old, recent)]);
  });
  SpreadsheetApp.flush();
  console.log('demographics ' + start + '..' + end + ' ' + rows.length + ' rows');
}

// 書く 1 行を決める（上の「内わけは日ごとに 1 回だけ」）。r は今回の値、old はシートの今の行（なければ null）
function demoFinalRow_(r, old, recent) {
  var last = r.length - 1;
  var out = r.slice();
  if (r[0] >= recent) {
    for (var i = 2; i < last; i++) out[i] = ''; // まだ直る日は合計だけ
    return out;
  }
  if (old && String(old[last]).indexOf(DEMO_FINAL) >= 0) {
    // 確定ずみの行: 合計も内わけの数も前のまま。新しい値で空になった区分だけ空にする。
    // 合計が変わっていたら、ちがう時の数がまざらないように内わけを全部空にする（Codex A7 P2）
    var changed = String(old[1]) !== String(r[1]);
    out[1] = old[1];
    for (var j = 2; j < last; j++) out[j] = changed || out[j] === '' ? '' : old[j];
    out[last] = old[last];
    return out;
  }
  out[last] = String(r[last]) + DEMO_FINAL;
  return out;
}

// 1 日 1 行にする。total = { 日: 人数 }、by = { 軸: { 値: { 日: 人数 } } }
// 人数のない区分は 0。ただし 1 つの軸で返った人数の合計が全体より少ない日は、Roblox が少人数の区分を
// かくしたので、その軸を全部空にする（返った区分から引き算で、かくされた区分の人数が分からないように。Codex A4 P1）。
// そのあと少ない人数をかくす（demoHide_）
function demoBuild_(total, by, now) {
  return Object.keys(total).sort().map(function (day) {
    var sum = { AgeGroupV2: 0, Gender: 0, Platform: 0 };
    Object.keys(sum).forEach(function (dim) {
      Object.keys(by[dim] || {}).forEach(function (v) { sum[dim] += by[dim][v][day] || 0; });
    });
    // DEMO_COLS にない区分（Roblox が新しく足した区分など）に人数がある軸は全部空（引き算で分からないように。Codex A6 P1）
    var unknown = {};
    Object.keys(sum).forEach(function (dim) {
      Object.keys(by[dim] || {}).forEach(function (v) {
        var known = DEMO_COLS.some(function (c) { return c[0] === dim && c[1] === v; });
        if (!known && (by[dim][v][day] || 0) > 0) unknown[dim] = true;
      });
    });
    var cells = DEMO_COLS.map(function (c) {
      if (unknown[c[0]] || sum[c[0]] < total[day]) return '';
      var s = (by[c[0]] || {})[c[1]];
      return s && s[day] !== undefined ? s[day] : 0;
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
    // 次のどれかがある軸は全部空にする（1 つでも少ない区分があると、空の区分の人数を引き算や
    // 「0 でないから 1 人以上」から決められてしまう。Codex A2・A5 P1）:
    //   全員が同じ区分・1〜(DEMO_MIN_COUNT-1) 人の区分・すでに空の区分
    var risky = idx.some(function (i) {
      var v = out[i];
      return v === '' || v === total || (typeof v === 'number' && v > 0 && v < DEMO_MIN_COUNT);
    });
    if (risky) idx.forEach(function (i) { out[i] = ''; });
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

// { 'yyyy-MM-dd': true }（最後の列に「（確定）」がある日）
function demoFinalDays_(sh) {
  var last = sh.getLastRow();
  var out = {};
  if (last < 2) return out;
  var tz = sh.getParent().getSpreadsheetTimeZone();
  var n = DEMO_HEADER.length;
  sh.getRange(2, 1, last - 1, n).getValues().forEach(function (r) {
    var k = demoKey_(r[0], tz);
    if (k && String(r[n - 1]).indexOf(DEMO_FINAL) >= 0) out[k] = true;
  });
  return out;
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
