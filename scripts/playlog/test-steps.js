// PLAY-STEPS-001: Code.gs の行動の記録の受け口を、まねの Apps Script で確かめる。使い方: node scripts/playlog/test-steps.js scripts/playlog/Code.gs
const vm=require('vm'),fs=require('fs');
const props={}, cache={}; let sheet=null, flushed=0;
function mkSheet(){const rows=[];return {rows,getLastRow:()=>rows.length,getLastColumn:()=>rows.reduce((m,r)=>Math.max(m,r.filter(x=>x!==''&&x!==undefined).length),0),getMaxColumns:()=>26,insertColumnsAfter(){},appendRow:r=>rows.push(r.slice()),setFrozenRows(){},getRange(a,b,c,d){
 if(typeof a==='string')return {setNumberFormat(){}};
 return {setNumberFormat(){},
  setValues(v){v.forEach((r,i)=>{const row=rows[a-1+i]||[];r.forEach((x,j)=>row[b-1+j]=x);rows[a-1+i]=row})},
  getDisplayValues:()=>{const out=[];for(let i=0;i<c;i++){const row=rows[a-1+i]||[];const o=[];for(let j=0;j<(d||1);j++)o.push(row[b-1+j]===undefined?'':String(row[b-1+j]));out.push(o)}return out}}},
 getMaxRows:()=>1000,insertRowsAfter(){}}}
const c={console,JSON,Math,Date,
 PropertiesService:{getScriptProperties:()=>({getProperty:k=>props[k]??null,setProperty:(k,v)=>{props[k]=v},setProperties:o=>{Object.assign(props,o)},deleteProperty:k=>delete props[k],getProperties:()=>props})},
 CacheService:{getScriptCache:()=>({get:k=>cache[k]??null,put:(k,v)=>{cache[k]=v}})},
 LockService:{getScriptLock:()=>{throw new Error('steps must not take the script lock')},getUserLock:()=>({tryLock:()=>true,releaseLock(){}})},
 SpreadsheetApp:{getActiveSpreadsheet:()=>({getSheetByName:()=>sheet,insertSheet:()=>(sheet=mkSheet())}),flush:()=>flushed++,Dimension:{ROWS:1}},
 Utilities:{formatDate:(d,tz,f)=>{const j=new Date(d.getTime()+9*3600e3).toISOString();return f.length>10?j.slice(0,19).replace('T',' '):j.slice(0,10)}},
 ContentService:{createTextOutput:t=>({setMimeType(){return this},text:t}),MimeType:{JSON:1}},
};
vm.createContext(c);vm.runInContext(fs.readFileSync(process.argv[2],'utf8')+';function lastDataRow_(sh){return sh.getLastRow()}',c);
const ST=()=>c.loadStepsState_(c.PropertiesService.getScriptProperties()); // 分けて書いた控えもつないで読む
const day=new Date(Date.now()+9*3600e3).toISOString().slice(0,10);
const row=(s)=>({hour:day+' 12',seconds:s,new:'new',last:'town',steps:'tryStart:5',ver:734});
const g=i=>String(i).padStart(8,'0')+'-0000-0000-0000-000000000000';
const call=(rows,i)=>JSON.parse(c.onSteps_(rows,g(i)).text);
const A=(x,m)=>{if(!x){console.log('FAIL',m);process.exitCode=1}else console.log('ok',m)};
let r=call([row(10),row(15),{bad:1}],1); A(r.ok&&r.kind==='steps'&&r.n===2&&r.drop===1,'n と drop を返す'); A(sheet===null,'5 行たまるまで書かない');
r=call([row(10)],1); A(r.dup===true,'同じ束は 2 回受けない'); A(ST().w.length===2,'重ねてためない');
delete cache['s_'+g(1)]; r=call([row(10)],1); A(r.dup===true,'キャッシュが消えても控えで見分ける');
r=call([row(20),row(25)],2); A(sheet===null,'4 行ではまだ');
r=call([row(30)],3); A(sheet&&sheet.rows.length===6&&ST().w.length===0&&flushed>=1,'5 行でまとめて書く・控えを空に（flush の数は、finally でも呼ぶので 1 以上）');
A(sheet.rows.slice(1).every(x=>x.length===6)&&sheet.rows.slice(1).map(x=>x[1]).sort().join()==='10,15,20,25,30','6 列・時刻と id なし・全部の行');
r=JSON.parse(c.onSteps_([row(5)],'=evil').text); A(r.ok===false,'GUID でない id は受けない');
// ためている間に期限をこえた行は、シートに出さずに捨てる
const old=new Date(Date.now()+9*3600e3-200*86400e3).toISOString().slice(0,10);
let st=JSON.parse(props.STEPS_STATE); st.w=[[old+' 12',10,'new','town','',1],[old+' 12',15,'new','town','',1]]; props.STEPS_STATE=JSON.stringify(st);
r=call([row(40)],4); A(ST().w.length===1&&sheet.rows.length===6,'ためている古い行は次に受けた時に捨てる');
st=JSON.parse(props.STEPS_STATE); st.w.push([old+' 12',10,'new','town','',1]); props.STEPS_STATE=JSON.stringify(st);
c.purgeOldSteps_(); A(ST().w.length===1,'1 日 1 回の消し方でも、ためている古い行を捨てる');
// 控えを書くのに失敗したら、シートには書かない（送り直しで二重にならない）
const realSet=c.PropertiesService.getScriptProperties;
c.PropertiesService.getScriptProperties=()=>({...realSet(),setProperty(){throw new Error('quota')},setProperties(){throw new Error('quota')}});
let threw=false; try{call([row(45),row(50),row(55),row(60)],5)}catch(e){threw=true}
A(threw&&sheet.rows.length===6,'控えの書きこみが失敗したらシートに書かない');
c.PropertiesService.getScriptProperties=realSet;
r=call([row(45),row(50),row(55),row(60)],5); A(sheet.rows.length===11&&!r.dup,'送り直しで 1 回だけ書かれる');
// シートへの書きこみが失敗しても、行は失わない（次の回にためている行へもどる）
const sv=sheet.getRange; let fail=true;
sheet.getRange=function(){const g=sv.apply(sheet,arguments);if(fail)g.setValues=()=>{throw new Error('sheet')};return g};
threw=false; try{call([row(65),row(70),row(75),row(80),row(85)],6)}catch(e){threw=true}
A(threw&&sheet.rows.length===11&&ST().p.length===5,'シートに書けなかった行は p にのこる');
fail=false; r=call([row(65)],6); A(r.dup===true,'同じ束の送り直しは受けない');
r=call([row(90)],7); A(sheet.rows.length===17&&ST().p.length===0,'次の回に、書けなかった 5 行と新しい 1 行をまとめて書く');
props.STEPS_STATE='{broken'; threw=false; try{call([row(95)],8)}catch(e){threw=true} A(threw,'控えがこわれていたら空にもどさず失敗にする');

// ---- PLAY-STEPS-003: 新しい 4 列（様子のならび・ラッシュ終了理由・ラッシュの破壊・回数）----
const full=(sec,o)=>Object.assign(row(sec),{last:'town13',flow:'gym:2,try:6,town13:22,town1:48',rushEnd:'shrink',rush:'s5:1,s10:2,s15:2,s20:2,s30:2,first:3',counts:'attack:12,building:3'},o||{});
let before=sheet.rows.length;
props.STEPS_STATE=JSON.stringify({w:[],s:[],p:[]});
// 古い 6 列の行と新しい列の行が まざっても通る。名前・式・空白・日本語・知らない英字は落ちる
const bad=[
 full(100,{flow:'Ryota123:5'}), full(105,{flow:'=HYPERLINK("x"):5'}), full(110,{flow:'gym:2, try:6'}), full(115,{flow:'ジム:2'}),
 full(120,{rushEnd:'kicked'}), full(125,{rush:'s5:3,s10:1,s15:1,s20:1,s30:1'}), full(130,{counts:'attack:1,building:1,name:2'}),
 full(135,{rushEnd:'',rush:'s5:1,s10:1,s15:1,s20:1,s30:1'}), full(140,{counts:5}), full(145,{flow:undefined}),
 Object.assign(row(150),{flow:'gym:2'}), full(155,{rushEnd:'full',rush:'=1+1'}),
];
r=call([row(200),full(205),full(210,{rushEnd:'',rush:'',flow:''}),full(215,{rushEnd:'quit',rush:'s5:0,s10:0,s15:0,s20:0,s30:0'}),full(220,{rushEnd:'full'})].concat(bad),20);
A(r.ok&&r.n===5&&r.drop===bad.length,'古い 6 列の行・正しい新しい行は通り、名前・式・空白・日本語・知らない理由・へる累計・足りない列は落ちる（n='+r.n+' drop='+r.drop+'）');
A(sheet.rows.length===before+5,'5 行たまったので書く');
A(sheet.rows[0].length===10&&sheet.rows[0][6]==='様子のならび（英字:入ってからの秒）'&&sheet.rows[0][9]==='回数（技・ビル）','見出しの右に 4 列（前の 6 列はそのまま）');
const added=sheet.rows.slice(before);
A(added.every(x=>x.length===10),'書いた行はみな 10 列');
const old6=added.find(x=>x[1]===200); A(old6&&old6.slice(6).every(v=>v==='')&&old6[4]==='tryStart:5','古い行は新しい 4 列が空・前の 6 列の中身は同じ');
const nw=added.find(x=>x[1]===205); A(nw&&nw[6]==='gym:2,try:6,town13:22,town1:48'&&nw[7]==='shrink'&&nw[8].startsWith('s5:1')&&nw[9]==='attack:12,building:3','新しい行は 4 列に入る');
A(added.find(x=>x[1]===210)[7]===''&&added.find(x=>x[1]===215)[8]==='s5:0,s10:0,s15:0,s20:0,s30:0','ラッシュをしていない回は空・破壊 0 も通る');
r=call([full(160,{userId:'123',name:'Ryota'})],23); A(r.n===1&&!JSON.stringify(sheet.rows).concat(props.STEPS_STATE).includes('123')&&!props.STEPS_STATE.includes('Ryota'),'知らない欄（userId・name）は書かない・ためない');
A(!JSON.stringify(sheet.rows).includes('Ryota')&&!JSON.stringify(sheet.rows).includes('HYPERLINK'),'名前らしい文字・式はシートに出ない');
// 40 こまで・41 こは落ちる
const f40=Array.from({length:40},(_,i)=>(i%2?'town13':'town1')+':'+i).join(',');
r=call([full(300,{flow:f40}),full(305,{flow:f40+',gym:99'})],21); A(r.n===1&&r.drop===1,'様子のならびは 40 こまで');
// ためていた前の版の 6 列の行と新しい行をいっしょに書く時もそろう
props.STEPS_STATE=JSON.stringify({w:[[day+' 12',10,'new','town','',1]],s:[],p:[]});
before=sheet.rows.length; r=call([full(400),full(405),full(410),full(415)],22);
A(sheet.rows.length===before+5&&sheet.rows.slice(before).every(x=>x.length===10),'前の版でためた 6 列の行も 10 列にそろえて書く');
// 長い行（Codex A1 P1）: プロパティ 1 つは 8000 文字まで（分けて書く）・5 行たまるまで書かない・シートに書けなくても p を失わない
const longSteps=Array.from({length:40},(_,i)=>'rushAgain:'+(10000+i)).join(',');
const longFlow=Array.from({length:40},(_,i)=>'townWalk:'+(10000+i)).join(',');
props.STEPS_STATE=JSON.stringify({w:[],s:Array.from({length:60},(_,i)=>g(1000+i)),p:[]});
const sizes=[]; const rs=c.PropertiesService.getScriptProperties;
c.PropertiesService.getScriptProperties=()=>({...rs(),setProperty(k,v){sizes.push(v.length);props[k]=v},setProperties(o){for(const k in o){sizes.push(o[k].length);props[k]=o[k]}}});
before=sheet.rows.length;
for(let i=0;i<4;i++) call([full(500+i*5,{steps:longSteps,flow:longFlow})],30+i);
A(sheet.rows.length===before&&ST().w.length===4,'長い行でも 5 行たまるまで書かない（4 行は ためたまま）');
fail=true; threw=false; try{call([1,2,3,4,5].map(i=>full(600+i*5,{steps:longSteps,flow:longFlow})),40)}catch(e){threw=true}
A(threw&&sheet.rows.length===before&&ST().p.length===9&&JSON.parse(props.STEPS_STATE).c>=2,'長い行でシートに書けなくても、9 行は分けた控えの p にのこる（'+(JSON.parse(props.STEPS_STATE).c)+' こに分けた）');
r=call([full(700)],40); A(r.dup===true,'同じ束の送り直しは受けない（長い行でも）');
fail=false; call([full(705)],41);
A(sheet.rows.length===before+10&&ST().p.length===0&&ST().w.length===0,'次の回に、のこした 9 行と新しい 1 行をまとめて書く');
A(props.STEPS_STATE.length<=8000&&!('STEPS_STATE_1' in props),'書けたあとは 1 つにもどり、分けた分は消す');
c.PropertiesService.getScriptProperties=rs;
A(Math.max(...sizes)<=8000,'長い行でもプロパティ 1 つは 8000 文字まで（最大 '+Math.max(...sizes)+'）');
// 最初の破壊の秒と累計が合わない行は落ちる（Codex A1 P2）
r=call([full(800,{rushEnd:'full',rush:'s5:0,s10:0,s15:0,s20:0,s30:0,first:999'}),full(805,{rush:'s5:1,s10:1,s15:1,s20:1,s30:1'}),
 full(810,{rush:'s5:0,s10:0,s15:1,s20:1,s30:1,first:3'}),full(815,{rush:'s5:1,s10:1,s15:1,s20:1,s30:1,first:12'}),
 full(820,{rush:'s5:0,s10:1,s15:1,s20:1,s30:1,first:5'}),full(825,{rush:'s5:0,s10:0,s15:0,s20:0,s30:1,first:30'}),
 full(830,{rush:'s5:0,s10:0,s15:0,s20:0,s30:0,first:30'}),full(835,{rush:'s5:0,s10:0,s15:0,s20:0,s30:1,first:31'})],42);
A(r.n===2&&r.drop===6,'first と累計が合わない行（first:999・first なしで 1 以上・first より後の区切りが 0・first より前の区切りに 1・first:30 で 30 秒の累計 0・first:31）は落ち、合う行（5 秒ちょうど・30 秒ちょうど）は通る（n='+r.n+'）');
// 新しい列のある行は、前からの「出た時にしていた事」「した事」も決まった英字だけ（Codex A2 P2）。古い 6 列の行は今までどおり
r=call([full(900,{last:'Ryota123'}),full(905,{steps:'Ryota123:5'}),full(910,{steps:'attack:3,kid42:7'}),full(915,{last:'none',steps:'attack:3,rushTeam:40'}),Object.assign(row(920),{last:'Ryota123'})],43);
A(r.n===2&&r.drop===3,'新しい列のある行の last・steps に名前らしい英字があれば落ちる・決まった英字なら通る・古い行は前のまま（n='+r.n+'）');
A(!JSON.stringify(sheet.rows).concat(JSON.stringify(ST())).includes('kid42'),'名前らしい英字はシートにも控えにも入らない');
// 6 列のままのシートで古い行を消すとき、ない列をささない（Codex A1 P2）
const sh6=mkSheet(); sh6.getMaxColumns=()=>6; let delW=0; const g6=sh6.getRange;
sh6.getRange=function(a,b,cc,d){const x=g6.apply(sh6,arguments);x.deleteCells=()=>{delW=d};return x};
sh6.rows.push(['日と時間帯',1,2,3,4,5],[old+' 12',10,'new','town','',1]);
const keep=sheet; sheet=sh6; c.purgeOldSteps_(); sheet=keep;
A(delW===6,'6 列のシートでは 6 列だけ消す（'+delW+'）');
// 新しい列のない前の版のゲームの行だけなら、シートは 6 列のまま（新しいシートで確かめる）
sheet=null; props.STEPS_STATE=JSON.stringify({w:[],s:[],p:[]});
call([row(700),row(705),row(710),row(715),row(720)],50);
A(sheet.rows[0].length===6&&sheet.rows.slice(1).every(x=>x.length===6),'STEPS_DETAIL = false（新しい列なし）だけなら 6 列のまま');
