'use strict';
const fs=require('node:fs'),p=require('node:path'),c=require('node:crypto'),zlib=require('node:zlib');
const source=process.argv[2],nativeArchive=process.argv[3];
const output=process.argv[4];if(!source||!nativeArchive||!output)throw Error('Usage: node build-doctrine-delta.cjs V22_PACKAGE NATIVE_GAMELOGIC_PAK OUTPUT_DIR');
const plan=JSON.parse(fs.readFileSync(p.join(output,'selection-plan-detail.json'),'utf8'));
const sha=b=>c.createHash('sha256').update(b).digest('hex');
function records(s){const map=new Map();for(let m of s.matchAll(/^\{"([^"]+)"\r?\n[\s\S]*?^\}/gm)){const text=m[0],id=m[1];if(map.has(id))throw Error('Duplicate '+id);const field=re=>text.match(re)?.[1];const row={id,text,button:field(/\{button "([^"]+)"\}/),group:field(/\{group "([^"]+)"\}/),delay:Number(field(/\{delay (\d+)\}/)),interval:Number(field(/\{interval (\d+)\}/)),cost:Number(field(/\{cost (\d+(?:\.\d+)?)\}/)),content:field(/\{content "([^"]+)"\}/),doctrine:field(/\{doctrine ([^}]+)\}/),level:field(/\{level ([^}]+)\}/)};if(!row.button||!row.group||!row.content||!Number.isFinite(row.cost)||row.level!=='1')throw Error('Unexpected shape '+id);map.set(id,row)}return map}
function luaRows(s){let m=new Map();for(let l of s.split(/\r?\n/)){let a=l.match(/\bunit\s*=\s*"([^"]+)"/);if(a){if(m.has(a[1]))throw Error('Duplicate Lua '+a[1]);m.set(a[1],l)}}return m}
function replaceOnce(s,re,val){let m=s.match(re);if(!m)throw Error('Expected field '+re);return s.replace(re,val)}
function removeDoctrine(s){return s.replace(/^\s{2}\{doctrine [^}]+\}\r?\n/m,'')}
function update(row,era,faction,theme,tier,dp){
 const delay=[0,300,900,1800][tier],interval=[0,240,300,480][tier],doc=era+'_'+faction+'_'+theme;
 if(delay<row.delay||interval<row.interval)throw Error('Reduced preexisting wait '+row.id);
 let s=removeDoctrine(row.text);
 s=replaceOnce(s,/\{delay \d+\}/,'{delay '+delay+'}');
 s=replaceOnce(s,/\{interval \d+\}/,'{interval '+interval+'}');
 s=replaceOnce(s,/\{tags "[^"]+"\}/,'{tags "all doctrine '+faction+' '+era+'"}');
 s=replaceOnce(s,/\{group "[^"]+"\}/,'{group "doctrine_t'+tier+'"}');
 s=replaceOnce(s,/\{button "[^"]+"\}/,'{button "doctrine"}');
 s=replaceOnce(s,/\{cost \d+(?:\.\d+)?\}/,'{cost '+dp+'}');
 s=replaceOnce(s,/\{squad_cost_factor \d+(?:\.\d+)?\}/,'{squad_cost_factor 0}');
 if(!/\{research_stage\s+/.test(s))s=replaceOnce(s,/\{level 1\}/,'{level 1} {research_stage 1}');
 else if(!/\{research_stage 1\}/.test(s))throw Error('Unexpected research stage '+row.id);
 const eol=s.includes('\r\n')?'\r\n':'\n';s=s.slice(0,-1)+'  {doctrine '+doc+'}'+eol+'}';
 // Exclude only documented purchase/menu/economy metadata, all other record bytes must agree.
 function economicFields(x){return removeDoctrine(x).replace(/\{(?:delay|interval|cost|squad_cost_factor) \d+(?:\.\d+)?\}/g,'{economic}').replace(/\{(?:tags|group|button) "[^"]+"\}/g,'{menu}').replace(/\s\{research_stage 1\}/g,'')}
 if(economicFields(s)!==economicFields(row.text))throw Error('Altered non-economic data '+row.id);
 return {text:s,delay,interval,doc,tier,dp};
}
function zip(file){
 const f=fs.openSync(file,'r'),size=fs.fstatSync(f).size;
 const get=(offset,n)=>{let b=Buffer.alloc(n),o=0;while(o<n){const k=fs.readSync(f,b,o,n-o,offset+o);if(!k)throw Error('short ZIP read');o+=k}return b};
 const tail=get(Math.max(size-65557,0),Math.min(size,65557));let i=tail.lastIndexOf(Buffer.from([0x50,0x4b,5,6]));if(i<0)throw Error('EOCD');
 let count=tail.readUInt16LE(i+10),off=tail.readUInt32LE(i+16),sz=tail.readUInt32LE(i+12);
 if(off===0xffffffff||sz===0xffffffff||count===0xffff){let loc=size-tail.length+i-20;let b=get(loc,20);if(b.readUInt32LE(0)!==0x07064b50)throw Error('zip64');let h=get(Number(b.readBigUInt64LE(8)),56);count=Number(h.readBigUInt64LE(32));sz=Number(h.readBigUInt64LE(40));off=Number(h.readBigUInt64LE(48));}
 let cd=get(off,sz),entries=new Map();i=0;
 for(let j=0;j<count;j++){if(cd.readUInt32LE(i)!==0x02014b50)throw Error('central directory');const n=cd.readUInt16LE(i+28),x=cd.readUInt16LE(i+30),cl=cd.readUInt16LE(i+32),name=cd.subarray(i+46,i+46+n).toString('utf8');let len=cd.readUInt32LE(i+20),loc=cd.readUInt32LE(i+42);
 if(len===0xffffffff||loc===0xffffffff){let k=i+46+n,end=k+x;while(k<end){let code=cd.readUInt16LE(k),ss=cd.readUInt16LE(k+2);if(code===1){let at=k+4;if(cd.readUInt32LE(i+24)===0xffffffff)at+=8;if(len===0xffffffff){len=Number(cd.readBigUInt64LE(at));at+=8}if(loc===0xffffffff)loc=Number(cd.readBigUInt64LE(at));break}k+=4+ss}}
 if(entries.has(name))throw Error('Duplicate ZIP entry');entries.set(name,{loc,len,method:cd.readUInt16LE(i+10),crc:cd.readUInt32LE(i+16)});i+=46+n+x+cl}
 return {has:name=>entries.has(name),bytes(name){let e=entries.get(name);if(!e)throw Error('missing '+name);let h=get(e.loc,30),b=get(e.loc+30+h.readUInt16LE(26)+h.readUInt16LE(28),e.len),d=e.method===0?b:zlib.inflateRawSync(b);if((zlib.crc32(d)>>>0)!==e.crc)throw Error('CRC '+name);return d},close(){fs.closeSync(f)}}
}
const native=zip(nativeArchive);
const ui=zip(p.join(source,'resource/interface.pak'));
const changes=[],moves=[],phaseReports=[],iconsChecked=new Set(),pending=new Map();
try{
 const settings=native.bytes('set/multiplayer/units/settings.set').toString('utf8');
 for(let tier=1;tier<=3;tier++){let b=settings.match(new RegExp('\\(define "doctrine_t'+tier+'"[\\s\\S]*?^\\)','m'))?.[0];if(!b||!b.includes('{delay '+[0,300,900,1800][tier]+'}')||!b.includes('{group "doctrine_t'+tier+'"}')||!b.includes('{doctrine %d}')||!b.includes('{cost %cost}'))throw Error('Native schema mismatch')}
 for(const item of plan){
  const {era,faction,rel}=item,raw=fs.readFileSync(p.join(source,rel),'utf8');if(sha(raw)!==item.rawHash)throw Error('Plan source changed '+rel);
  const old=records(raw),selected=new Map(),existing=new Set();
  for(const [theme,list] of Object.entries(item.selected)){
   const existingCount=[0,0,0,0],assigned=[0,0,0,0],total=list.length;
   for(const r of list.filter(x=>x.existing)){const live=old.get(r.id),tier=Number(live.group.match(/^doctrine_t([1-3])$/)?.[1]);if(!tier||live.button!=='doctrine'||live.doctrine!==era+'_'+faction+'_'+theme)throw Error('Existing doctrine drift '+r.id);existing.add(r.id);existingCount[tier]++;assigned[tier]++;selected.set(r.id,{...r,tier,dp:live.cost,theme,existing:true})}
   const limits=[0,Math.ceil(total/3),Math.ceil((total-Math.ceil(total/3))/2),Math.floor(total/3)];
   const prices={1:[15,20,25],2:[35,45,55],3:[65,80,90]};
   let newcomers=list.filter(x=>!x.existing).sort((a,b)=>a.delay-b.delay||a.cost-b.cost||a.group.localeCompare(b.group)||a.id.localeCompare(b.id,'en'));
   for(const r of newcomers){const minimum=r.delay>900?3:r.delay>300?2:1;
    let tier=[1,2,3].find(t=>t>=minimum&&assigned[t]<Math.max(limits[t],existingCount[t]));if(!tier)tier=[3,2,1].find(t=>t>=minimum);
    const dp=prices[tier][Math.min(2,assigned[tier])];assigned[tier]++;if(selected.has(r.id)||!old.has(r.id))throw Error('Duplicate or absent selected row '+r.id);selected.set(r.id,{...r,tier,dp,theme,existing:false});
   }
  }
  let removedAttrs=0,converted=0,final=raw.replace(/^\{"([^"]+)"\r?\n[\s\S]*?^\}/gm,(block,id)=>{
    const row=old.get(id),choice=selected.get(id);
    if(choice?.existing)return block;
    if(choice){let result=update(row,era,faction,choice.theme,choice.tier,choice.dp);converted++;moves.push({era,faction,id,originalButton:row.button,originalGroup:row.group,originalFictionalCost:row.cost,oldDelay:row.delay,oldInterval:row.interval,doctrine:result.doc,tier:result.tier,points:result.dp,delay:result.delay,interval:result.interval});
     for(let [dir,w,h] of [['unit_icon',144,72],['unit_icon_small',112,48]]){let stem='interface/scene/'+dir+'/'+id;if(!ui.has(stem+'.ebm'))throw Error('Missing EBM '+stem);for(let n=0;n<4;n++){let key=stem+'_0'+n+'.tga';if(!iconsChecked.has(key)){let b=ui.bytes(key);if(b.readUInt16LE(12)!==w||b.readUInt16LE(14)!==h||b[2]!==2||b[16]!==32)throw Error('Invalid card '+key);iconsChecked.add(key)}}}
     return result.text;
    }
    if(row.button==='doctrine')throw Error('Existing doctrine omitted '+id);
    if(row.doctrine){removedAttrs++;const text=removeDoctrine(block);if(text===block)throw Error('Invalid ordinary attr '+id);return text}
    return block;
  });
  const result=records(final);if(old.size!==result.size||[...old.keys()].some(id=>!result.has(id)))throw Error('Changed roster IDs');
  const byDoc={};let common=0;
  for(let [id,r] of result){let prev=old.get(id),choice=selected.get(id);if(r.content!==prev.content)throw Error('Changed unit content');
   if(choice){if(r.button!=='doctrine'||r.doctrine!==era+'_'+faction+'_'+choice.theme||r.group!=='doctrine_t'+choice.tier||r.cost!==choice.dp||r.cost<=0||r.cost>200)throw Error('Unreachable doctrine '+id);if(!r.text.includes('{squad_cost_factor 0}')||!r.text.includes('{research_stage 1}')||!r.text.includes('{tags "all doctrine '+faction+' '+era+'"}'))throw Error('Invalid hero budget marker '+id);if(choice.existing&&r.text!==prev.text)throw Error('Prior doctrine changed');byDoc[r.doctrine]??=0;byDoc[r.doctrine]++}
   else{common++;if(r.doctrine||r.button==='doctrine'||r.text!==removeDoctrine(prev.text))throw Error('Common mutated beyond stale doctrine '+id)}
  }
  let luaRel='resource/script/multiplayer/units/'+faction+'/'+era+'.'+faction+'.lua',lua=fs.readFileSync(p.join(source,luaRel),'utf8'),beforeLua=luaRows(lua);if(old.size!==beforeLua.size||[...old.keys()].some(id=>!beforeLua.has(id)))throw Error('AI roster before mismatch');
  let luaNew=lua.replace(/^.*\bunit\s*=\s*"([^"]+)".*$/gm,(line,id)=>{let choice=selected.get(id);if(!choice||choice.existing)return line;if(line.includes('"Doctrine"'))throw Error('Unexpected prior AI doctrine');let out=line.replace(/(type\s*=\s*\{\s*"Class\d+"\s*,)/,'$1 "Doctrine", "Tier'+choice.tier+'",');if(out===line)throw Error('AI type mismatch '+id);return out});
  let afterLua=luaRows(luaNew);if(afterLua.size!==beforeLua.size||[...beforeLua.keys()].some(id=>!afterLua.has(id)))throw Error('AI roster after mismatch');
  for(let [id,line] of beforeLua){let newLine=afterLua.get(id),choice=selected.get(id);if(choice){if(!newLine.includes('"Doctrine", "Tier'+choice.tier+'"'))throw Error('Missing AI doctrine');if(choice.existing&&newLine!==line)throw Error('Existing AI changed');if(!choice.existing&&newLine.replace(', "Doctrine", "Tier'+choice.tier+'"','')!==line)throw Error('Non-role AI data changed')}else if(newLine!==line||newLine.includes('"Doctrine"'))throw Error('Common AI changed')}
  if(Object.values(byDoc).reduce((a,b)=>a+b,0)!==selected.size||common+selected.size!==old.size)throw Error('Incorrect row totals');
  for(let [f,b,a] of [[rel,raw,final],[luaRel,lua,luaNew]]){if(a===b)continue;pending.set(f,a);changes.push({relativePath:f,beforeSHA256:sha(b),afterSHA256:sha(a)})}
  phaseReports.push({era,faction,total:old.size,existing:existing.size,newExclusive:converted,common,doctrines:byDoc,ordinaryAttrsRemoved:removedAttrs});
 }
}finally{native.close();ui.close()}
const totals=phaseReports.reduce((x,r)=>({rows:x.rows+r.total,oldExclusive:x.oldExclusive+r.existing,newExclusive:x.newExclusive+r.newExclusive,common:x.common+r.common,ordinaryAttrsRemoved:x.ordinaryAttrsRemoved+r.ordinaryAttrsRemoved,doctrineIDs:x.doctrineIDs+Object.keys(r.doctrines).length}),{rows:0,oldExclusive:0,newExclusive:0,common:0,ordinaryAttrsRemoved:0,doctrineIDs:0});
if(totals.rows!==3017||totals.oldExclusive!==23||totals.newExclusive!==716||totals.common!==2278||totals.doctrineIDs!==83)throw Error('Unexpected final totals '+JSON.stringify(totals));
const delta=p.join(output,'delta');if(fs.existsSync(delta))throw Error('Delta already exists');for(const [f,s] of pending){const dest=p.join(delta,f);fs.mkdirSync(p.dirname(dest),{recursive:true});fs.writeFileSync(dest,s)}
for(const x of changes){if(sha(fs.readFileSync(p.join(source,x.relativePath)))!==x.beforeSHA256||sha(fs.readFileSync(p.join(delta,x.relativePath)))!==x.afterSHA256)throw Error('File hash mismatch')}
fs.writeFileSync(p.join(output,'doctrine-validation.json'),JSON.stringify({totals,sourceV22Unchanged:true,changedFiles:changes,phaseReports,moves,matchingIconFramesChecked:iconsChecked.size,rosterIDsUnchanged:true,nativeSchemaVerified:true,allContentAndNonEconomyFieldsUnchanged:true,commonAndExclusiveDisjoint:true,aiIDsUnchanged:true,localizationSeparate:true,runtimeNotTested:true},null,2));
console.log(JSON.stringify({totals,files:changes.length,matchingIconFramesChecked:iconsChecked.size,delta},null,2));

