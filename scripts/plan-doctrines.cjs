'use strict';
const fs=require('node:fs'),p=require('node:path'),c=require('node:crypto');
const source=process.argv[2];
const output=process.argv[3];if(!source||!output)throw Error('Usage: node plan-doctrines.cjs V22_PACKAGE NEW_OUTPUT_DIR'); if(fs.existsSync(p.join(output,'selection-plan.json'))||fs.existsSync(p.join(output,'selection-plan-detail.json')))throw Error('Plan target exists'); fs.mkdirSync(output,{recursive:true});
const phases=['early','mid','late'],factions=['aus','bel','bul','eng','fra','ger','ita','rus','srb','tur'];
const themes=['allround','defensive','offensive','irregular'];
const prefs={
 allround:['inf1','empl','vehicles','inf1c','inf1b','vehicles2','inf2','tanks','inf1'],
 defensive:['empl','inf2','empl','inf1','empl','inf1c','vehicles2','empl','vehicles'],
 offensive:['inf1c','tanks','vehicles','inf1','inf1c','tanks','vehicles2','inf1c','inf1'],
 irregular:['inf1b','inf1c','inf1b','inf2','inf1c','vehicles','inf1b','inf1c','inf1']
};
const sha=b=>c.createHash('sha256').update(b).digest('hex');
function records(s){const map=new Map();for(let m of s.matchAll(/^\{"([^"]+)"\r?\n[\s\S]*?^\}/gm)){const text=m[0],id=m[1];if(map.has(id))throw Error('Duplicate '+id);const field=re=>text.match(re)?.[1];const row={id,text,button:field(/\{button "([^"]+)"\}/),group:field(/\{group "([^"]+)"\}/),delay:Number(field(/\{delay (\d+)\}/)),interval:Number(field(/\{interval (\d+)\}/)),cost:Number(field(/\{cost (\d+(?:\.\d+)?)\}/)),content:field(/\{content "([^"]+)"\}/),doctrine:field(/\{doctrine ([^}]+)\}/),level:field(/\{level ([^}]+)\}/)};if(!row.button||!row.group||!row.content||!Number.isFinite(row.cost)||row.level!=='1')throw Error('Unexpected shape '+id);map.set(id,row)}return map}
function family(id){return id.replace(/_(\d+)(?=_con(?:_|\())/,'_VAR')}
function variant(id){return Number(id.match(/_(\d+)(?=_con(?:_|\())/)?.[1]||0)}
function count(rows,k){let m=new Map();for(let r of rows)m.set(r[k],(m.get(r[k])||0)+1);return m}
const anchors={defensive:new Set(['empl','inf2','vehicles2']),offensive:new Set(['inf1c','tanks','vehicles','vehicles2']),irregular:new Set(['inf1b','inf1c','inf2'])};
function plan(rows,active,target){
 const current=rows.filter(r=>r.button==='doctrine'),common=rows.filter(r=>r.button!=='doctrine'),counts=count(common,'button'),groups=count(common,'group'),fam=new Map(),used=new Set();
 for(const r of common){const k=family(r.id);if(!fam.has(k))fam.set(k,[]);fam.get(k).push(r)}
 const selected=Object.fromEntries(active.map(t=>[t,[]]));selected.allround.push(...current.map(r=>({...r,existing:true})));
 const movedB=new Map(),movedG=new Map(),movedF=new Map();
 function eligible(r){
  if(used.has(r.id)||!['inf1','inf1b','inf1c','inf2','empl','vehicles','vehicles2','tanks'].includes(r.button))return false;
  if(['supply1','single_medic','single_officer','single_eng'].includes(r.group))return false;
  const nb=counts.get(r.button),ng=groups.get(r.group),f=family(r.id),nf=fam.get(f).length;
  if(nb-(movedB.get(r.button)||0)<=Math.max(1,Math.ceil(nb*0.50)))return false;
  if(ng-(movedG.get(r.group)||0)<=Math.max(1,Math.ceil(ng*0.50)))return false;
  if(nf>1 && nf-(movedF.get(f)||0)<=Math.min(2,nf-1))return false;
  if(/^inf1/.test(r.button)){
   if(r.group==='squad_1')return false;
   if(nf>1&&variant(r.id)===Math.min(...fam.get(f).map(x=>variant(x.id))))return false;
   if(r.group==='squad_2'&&nf<3)return false;
  }
  return true;
 }
 function choose(theme,index){
  const wish=prefs[theme][index%prefs[theme].length],inTheme=selected[theme],themeButtons=count(inTheme.filter(r=>!r.existing),'button');
  let pool=common.filter(eligible);if(!pool.length)return null;
  function score(r){
   let s=(r.button===wish?1000:0)+(anchors[theme]?.has(r.button)?150:0)-(themeButtons.get(r.button)||0)*15;
   s+=Math.min(4,variant(r.id))*3 + (r.group==='squad_4'?12:r.group==='squad_3'?8:0);
   s+=Math.min(20,r.delay/30) + Math.min(20,r.cost/100);
   // No single source family is reserved across this phase if a common alternative can remain.
   s-= (movedF.get(family(r.id))||0)*25;
   return s;
  }
  pool.sort((a,b)=>score(b)-score(a)||a.id.localeCompare(b.id,'en'));return pool[0];
 }
 let progress=true;
 while(progress && active.some(t=>selected[t].length<target)){
  progress=false;for(let t of active){if(selected[t].length>=target)continue;let r=choose(t,selected[t].length);if(!r)continue;selected[t].push(r);used.add(r.id);movedB.set(r.button,(movedB.get(r.button)||0)+1);movedG.set(r.group,(movedG.get(r.group)||0)+1);const f=family(r.id);movedF.set(f,(movedF.get(f)||0)+1);progress=true}
 }
 return {selected,complete:active.every(t=>selected[t].length>=target&&(!anchors[t]||selected[t].filter(r=>anchors[t].has(r.button)).length>=3)),commonRemaining:common.length-used.size,used:used.size,commonBefore:common.length};
}
const reports=[],all=[];
for(let era of phases)for(let faction of factions){
 const rel='resource/set/multiplayer/units/ww1_skirmish/'+era+'/units_'+faction+'.set',raw=fs.readFileSync(p.join(source,rel),'utf8'),rows=[...records(raw).values()],existing=rows.filter(r=>r.button==='doctrine').length;
 const max=Math.min(4,Math.max(1,Math.floor(rows.length*0.35/9)));
 let chosen=null;const subsets=[0,1,2,3,4,5,6,7].map(bits=>['allround',...themes.slice(1).filter((t,i)=>bits&(1<<i))]).sort((a,b)=>b.length-a.length||[...themes.slice(1)].reduce((v,t,i)=>v+(Number(b.includes(t))-Number(a.includes(t)))*(4>>i),0));for(let active of subsets){if(active.length>max)continue;const a=plan(rows,active,9);if(a.complete){chosen=a;break}}
 if(!chosen){const target=Math.max(existing,Math.min(9,Math.floor(rows.length*0.35)));chosen=plan(rows,['allround'],target)}
 const selected=Object.entries(chosen.selected).map(([name,recs])=>({name,ids:recs.map(x=>x.id),count:recs.length,composition:Object.fromEntries(count(recs,'button'))}));
 reports.push({era,faction,rows:rows.length,existing,commonBefore:chosen.commonBefore,commonRemaining:chosen.commonRemaining,selected,newExclusive:chosen.used,accidental:rows.filter(r=>r.button!=='doctrine'&&r.doctrine).length});
 all.push({era,faction,rel,rawHash:sha(raw),selected:chosen.selected});
}
fs.writeFileSync(p.join(output,'selection-plan.json'),JSON.stringify(reports,null,2));
fs.writeFileSync(p.join(output,'selection-plan-detail.json'),JSON.stringify(all.map(x=>({...x,selected:Object.fromEntries(Object.entries(x.selected).map(([t,r])=>[t,r.map(({text,content,...y})=>y)]))})),null,2));
console.log(JSON.stringify({total:reports.reduce((a,r)=>a+r.rows,0),before:reports.reduce((a,r)=>a+r.existing,0),new:reports.reduce((a,r)=>a+r.newExclusive,0),accidental:reports.reduce((a,r)=>a+r.accidental,0),sets:reports.map(r=>({era:r.era,f:r.faction,common:r.commonRemaining,dc:r.selected.map(x=>x.name+':'+x.count).join(',')}))},null,2));



