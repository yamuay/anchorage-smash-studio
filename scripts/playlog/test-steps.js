// PLAY-STEPS-001: Code.gs の行動の記録の受け口を、まねの Apps Script で確かめる。使い方: node scripts/playlog/test-steps.js scripts/playlog/Code.gs
const vm=require('vm'),fs=require('fs');
const props={}, cache={}; let sheet=null, flushed=0;
function mkSheet(){const rows=[];return {rows,getLastRow:()=>rows.length,appendRow:r=>rows.push(r),setFrozenRows(){},getRange(a,b,c,d){return {setNumberFormat(){},setValues(v){v.forEach((r,i)=>rows[a-1+i]=r)},getDisplayValues:()=>rows.slice(a-1,a-1+c).map(r=>[String(r[0])])}},getMaxRows:()=>1000,insertRowsAfter(){}}}
const c={console,JSON,Math,Date,
 PropertiesService:{getScriptProperties:()=>({getProperty:k=>props[k]??null,setProperty:(k,v)=>{props[k]=v},deleteProperty:k=>delete props[k],getProperties:()=>props})},
 CacheService:{getScriptCache:()=>({get:k=>cache[k]??null,put:(k,v)=>{cache[k]=v}})},
 LockService:{getScriptLock:()=>{throw new Error('steps must not take the script lock')},getUserLock:()=>({tryLock:()=>true,releaseLock(){}})},
 SpreadsheetApp:{getActiveSpreadsheet:()=>({getSheetByName:()=>sheet,insertSheet:()=>(sheet=mkSheet())}),flush:()=>flushed++,Dimension:{ROWS:1}},
 Utilities:{formatDate:(d,tz,f)=>{const j=new Date(d.getTime()+9*3600e3).toISOString();return f.length>10?j.slice(0,19).replace('T',' '):j.slice(0,10)}},
 ContentService:{createTextOutput:t=>({setMimeType(){return this},text:t}),MimeType:{JSON:1}},
};
vm.createContext(c);vm.runInContext(fs.readFileSync(process.argv[2],'utf8')+';function lastDataRow_(sh){return sh.getLastRow()}',c);
const day=new Date(Date.now()+9*3600e3).toISOString().slice(0,10);
const row=(s)=>({hour:day+' 12',seconds:s,new:'new',last:'town',steps:'tryStart:5',ver:734});
const g=i=>'0000000'+i+'-0000-0000-0000-000000000000';
const call=(rows,i)=>JSON.parse(c.onSteps_(rows,g(i)).text);
const A=(x,m)=>{if(!x){console.log('FAIL',m);process.exitCode=1}else console.log('ok',m)};
let r=call([row(10),row(15),{bad:1}],1); A(r.ok&&r.kind==='steps'&&r.n===2&&r.drop===1,'n と drop を返す'); A(sheet===null,'5 行たまるまで書かない');
r=call([row(10)],1); A(r.dup===true,'同じ束は 2 回受けない'); A(JSON.parse(props.STEPS_STATE).w.length===2,'重ねてためない');
delete cache['s_'+g(1)]; r=call([row(10)],1); A(r.dup===true,'キャッシュが消えても控えで見分ける');
r=call([row(20),row(25)],2); A(sheet===null,'4 行ではまだ');
r=call([row(30)],3); A(sheet&&sheet.rows.length===6&&JSON.parse(props.STEPS_STATE).w.length===0&&flushed===1,'5 行でまとめて書く・控えを空に');
A(sheet.rows.slice(1).every(x=>x.length===6)&&sheet.rows.slice(1).map(x=>x[1]).sort().join()==='10,15,20,25,30','6 列・時刻と id なし・全部の行');
r=JSON.parse(c.onSteps_([row(5)],'=evil').text); A(r.ok===false,'GUID でない id は受けない');
// ためている間に期限をこえた行は、シートに出さずに捨てる
const old=new Date(Date.now()+9*3600e3-200*86400e3).toISOString().slice(0,10);
let st=JSON.parse(props.STEPS_STATE); st.w=[[old+' 12',10,'new','town','',1],[old+' 12',15,'new','town','',1]]; props.STEPS_STATE=JSON.stringify(st);
r=call([row(40)],4); A(JSON.parse(props.STEPS_STATE).w.length===1&&sheet.rows.length===6,'ためている古い行は次に受けた時に捨てる');
st=JSON.parse(props.STEPS_STATE); st.w.push([old+' 12',10,'new','town','',1]); props.STEPS_STATE=JSON.stringify(st);
c.purgeOldSteps_(); A(JSON.parse(props.STEPS_STATE).w.length===1,'1 日 1 回の消し方でも、ためている古い行を捨てる');
// 控えを書くのに失敗したら、シートには書かない（送り直しで二重にならない）
const realSet=c.PropertiesService.getScriptProperties;
c.PropertiesService.getScriptProperties=()=>({...realSet(),setProperty(){throw new Error('quota')}});
let threw=false; try{call([row(45),row(50),row(55),row(60)],5)}catch(e){threw=true}
A(threw&&sheet.rows.length===6,'控えの書きこみが失敗したらシートに書かない');
c.PropertiesService.getScriptProperties=realSet;
r=call([row(45),row(50),row(55),row(60)],5); A(sheet.rows.length===11&&!r.dup,'送り直しで 1 回だけ書かれる');
// シートへの書きこみが失敗しても、行は失わない（次の回にためている行へもどる）
const sv=sheet.getRange; let fail=true;
sheet.getRange=function(){const g=sv.apply(sheet,arguments);if(fail)g.setValues=()=>{throw new Error('sheet')};return g};
threw=false; try{call([row(65),row(70),row(75),row(80),row(85)],6)}catch(e){threw=true}
A(threw&&sheet.rows.length===11&&JSON.parse(props.STEPS_STATE).p.length===5,'シートに書けなかった行は p にのこる');
fail=false; r=call([row(65)],6); A(r.dup===true,'同じ束の送り直しは受けない');
r=call([row(90)],7); A(sheet.rows.length===17&&JSON.parse(props.STEPS_STATE).p.length===0,'次の回に、書けなかった 5 行と新しい 1 行をまとめて書く');
props.STEPS_STATE='{broken'; threw=false; try{call([row(95)],8)}catch(e){threw=true} A(threw,'控えがこわれていたら空にもどさず失敗にする');
