'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib');
const source=process.argv[2]; if(!source || !process.argv[3] || !process.argv[4]) throw Error("Usage: node generate-skirmish.cjs MOD_RESOURCE OUTPUT GAME_RESOURCE");
const out=process.argv[3]||path.join(__dirname,'patch');
const factions=['aus','bel','bul','eng','fra','ger','ita','rus','srb','tur'];
const eras={early:[1914,1915],mid:[1916],late:[1917,1918]};
function zip(file){
 const f=fs.openSync(file,'r'),length=fs.fstatSync(f).size;
 const get=(offset,n)=>{let b=Buffer.alloc(n);if(fs.readSync(f,b,0,n,offset)!==n)throw Error('short read');return b};
 const tail=get(Math.max(length-65557,0),Math.min(length,65557));
 let i=tail.lastIndexOf(Buffer.from([0x50,0x4b,5,6])); if(i<0)throw Error('EOCD '+file);
 let count=tail.readUInt16LE(i+10),off=tail.readUInt32LE(i+16),size=tail.readUInt32LE(i+12);
 if(off===0xffffffff||size===0xffffffff||count===0xffff){let loc=length-tail.length+i-20; let p=get(loc,20);if(p.readUInt32LE(0)!==0x07064b50)throw Error('zip64');let h=get(Number(p.readBigUInt64LE(8)),56);count=Number(h.readBigUInt64LE(32));size=Number(h.readBigUInt64LE(40));off=Number(h.readBigUInt64LE(48));}
 let cd=get(off,size),entries=new Map();i=0;
 for(let j=0;j<count;j++){if(cd.readUInt32LE(i)!==0x02014b50)throw Error('central directory '+file);let n=cd.readUInt16LE(i+28),x=cd.readUInt16LE(i+30),c=cd.readUInt16LE(i+32);let name=cd.subarray(i+46,i+46+n).toString('utf8').replace(/\\/g,'/');let len=cd.readUInt32LE(i+20),loc=cd.readUInt32LE(i+42);if(len===0xffffffff||loc===0xffffffff){let k=i+46+n,end=k+x;while(k<end){let code=cd.readUInt16LE(k),sz=cd.readUInt16LE(k+2);if(code===1){let p=k+4;if(cd.readUInt32LE(i+24)===0xffffffff)p+=8;if(len===0xffffffff){len=Number(cd.readBigUInt64LE(p));p+=8}if(loc===0xffffffff)loc=Number(cd.readBigUInt64LE(p));break}k+=4+sz}}
 entries.set(name,{loc,len,method:cd.readUInt16LE(i+10)});i+=46+n+x+c}
 return {names:[...entries.keys()],read(name){let e=entries.get(name);if(!e)throw Error('missing '+name);let h=get(e.loc,30);let b=get(e.loc+30+h.readUInt16LE(26)+h.readUInt16LE(28),e.len);return (e.method===0?b:e.method===8?zlib.inflateRawSync(b):(()=>{throw Error('compression '+e.method)})()).toString('utf8').replace(/^\uFEFF/,'')},close(){fs.closeSync(f)}}
}
const set=zip(path.join(source,'set.pak')),scripts=zip(path.join(source,'script.pak'));
const prefix='set/multiplayer/units/conquest/';
const modBreeds=new Set(set.names.filter(n=>/^set\/breed\/mp\/.*\.set$/i.test(n)).map(n=>n.slice(10,-4).toLowerCase()));
const clean=s=>s.replace(/"(?:\\.|[^"\\])*"|;[^\r\n]*/g,m=>m[0]===';'?' '.repeat(m.length):m);
function blocks(s){const c=clean(s);let result=[],depth=[],start=-1,q=false,esc=false;for(let i=0;i<c.length;i++){let ch=c[i];if(q){if(esc)esc=false;else if(ch==='\\')esc=true;else if(ch==='"')q=false;continue}if(ch==='"'){q=true;continue}if(ch==='{'||ch==='('){if(!depth.length)start=i;depth.push(ch)}else if(ch==='}'||ch===')'){if(!depth.length)continue;let expected=ch==='}'?'{':'(';if(depth.at(-1)!==expected){depth=[];start=-1;continue}depth.pop();if(!depth.length&&start>=0){result.push({s:c.slice(start,i+1),line:c.slice(0,start).split('\n').length});start=-1}}}return result;}
const defs=new Map();
for(const b of blocks(set.read(prefix+'settings.set'))){let m=b.s.match(/^\(define\s+"([^"]+)"/);if(m){let content=b.s.match(/\{content\s+"([\s\S]*?)"\s*\}/);if(content)defs.set(m[1],content[1].replace(/\s+/g,' ').trim())}}
const issues=[],stats={},allEntities=new Set();
function scanEntities(dir){for(const e of fs.readdirSync(dir,{withFileTypes:true})){let file=path.join(dir,e.name);if(e.isDirectory())scanEntities(file);else if(/\.def$/i.test(e.name))allEntities.add(e.name.slice(0,-4).toLowerCase());else if(/\.pak$/i.test(e.name)){try{let z=zip(file);for(let n of z.names){if(/\.def$/i.test(n))allEntities.add(path.basename(n,'.def').toLowerCase())}z.close()}catch(err){issues.push({type:'archive-not-indexed',file:e.name,error:err.message})}}}}
scanEntities(path.join(source,'entity'));let z2=zip(path.join(source,'entity2.pak'));for(let n of z2.names)if(/\.def$/i.test(n))allEntities.add(path.basename(n,'.def').toLowerCase());z2.close();
const baseRes=process.argv[4];
if(fs.existsSync(path.join(baseRes,'entity')))scanEntities(path.join(baseRes,'entity'));
function params(s){let p={};for(const m of s.matchAll(/\b([A-Za-z][A-Za-z0-9_]*)\(([^()]*)\)/g))p[m[1]]=m[2].trim();return p;}
function luaMeta(side){const s=scripts.read('script/multiplayer/units/'+side+'/conquest.'+side+'.lua');let map=new Map();for(let line of s.split('\n')){if(!line.trim()||line.trim().startsWith('--'))continue;const id=line.match(/\bunit\s*=\s*"([^"]+)"/);if(!id)continue;function list(k){const m=line.match(new RegExp('\\b'+k+'\\s*=\\s*\\{([^}]*)\\}'));return m?[...m[1].matchAll(/"([^"]+)"/g)].map(x=>x[1]):[]}map.set(id[1],{base:list('base'),class:list('class'),roles:list('roles'),grade:Number(line.match(/grade\s*=\s*"Grade(\d)"/)?.[1]||0)})}return map;}
function classification(u,meta){
 const x=u.id.toLowerCase(),a=meta?.base||[],r=meta?.roles||[],cl=meta?.class||[];
 const vehNames=u.content.replace(/mp\/[^ )]+/g,'').replace(/[()*]/g,'').trim().split(/\s+/).filter(Boolean);
 const isVehicle=u.hasVehicle;let size=u.people, b,g,t,delay,interval,ai;
 const footOrMounted=!isVehicle || /squad_(with|cavalry)|squad_vehicle_with/.test(u.macro)&&!a.includes('Cannon')&&!a.includes('Tank')&&!a.includes('Vehicle');
 if(footOrMounted){
 const command=/officer|command|headquarters|_hq|hq_|staff/.test(x);
 const engineer=/engineer|sapper|pion[ie]|pioneer|miners|sappeur/.test(x);
 const medic=/medic|sanitar|ambulanc/.test(x);
 const scout=/scout|recon|periscope|observer/.test(x);
 const mounted=/cavalry|cavalr|horse_|uhlan|ulan_|lancier|lancer|dragoon|hussar|curassier|crurassier|cyclist/.test(x)||/cavalry/.test(u.macro);
 const single=size<=4&&!isVehicle;
 if(command||medic||engineer&&(size<=7||/engineer_3/.test(x))||single&&!mounted){
 b='inf2';t='infantry';g='single_1';delay=0;interval=30;ai=['Class3','Infantry','Team'];
 if(medic){g='single_medic';t+=' medic';interval=0}
 else if(command){g='single_officer';t+=' officer';delay=120;interval=180;ai.push('Command')}
 else if(/sniper|sharpshoot/.test(x)){g='single_sniper';t+=' sniper';delay=120;interval=180}
 else if(engineer){g='single_eng';t+=' engineer builder';interval=60}
 else if(/mg|machinegun/.test(x)){g='single_mg';interval=60}
 else if(/crew|tankman|artilleryman/.test(x)){g='single_crew';delay=150;interval=150}
 }else{
 b='inf1';t='infantry';let tier=2;
 if(/reserv|landwehr|landsturm|ersatz|conscript|militia|recruit|volunt|civique/.test(x))tier=1;
 else if(/elite|guard|grenadier|storm|sturm|veteran|alpen|alpini|mountain/.test(x)||size>=18)tier=3;
 if(mounted||engineer||/cavalry/.test(u.macro))tier=4;
 if(scout)g=tier>=3?'squad_4_recon':'squad_2_recon'; else g='squad_'+tier;
 if(engineer)t+=' engineer builder';
 delay=tier===4?120:tier===3?180:0;
 interval=tier===1?60:tier===2?0:120;
 ai=['Class'+(tier===1?3:tier===2?2:1),'Infantry','Squad'];
 }
 }else if(a.includes('Tank')||/tank|whippet|mark_[iv]+|a7v|lk_ii|ft17|schneider_ca|saint_chamond|fiat2000|char_2c|mk-viii|chamonds/.test(x)){
 b='tanks';g=cl.includes('Heavy')||u.cost>=2500?'heavy1':u.cost>=1300?'medium1':'light1';t=g.startsWith('heavy')?'heavy':g.startsWith('medium')?'medium':'light';delay=u.cost>=2500?420:240;interval=180;ai=['Class2','Tank',g.startsWith('heavy')?'Heavy':g.startsWith('medium')?'Medium':'Light'];
 }else if(a.includes('Cannon')||/maxim|hotchkiss|schwarzlose|vickers|machinegun|mg0[89]|mg08|mortar|werfer|_how|cannon|artillery|_gun_|obice|bl60|lfh16|\d*mm_|morser|_tak_|lefh|nordenfelt/.test(x)){
 b='empl'; const mg=/maxim|hotchkiss|schwarzlose|vickers|machinegun|mg0[89]|mg08/.test(x)||r.includes('MG');
 const mortar=/mortar|werfer/.test(x)||r.includes('Mortar');const heavy=!mg&&(cl.includes('Heavy')||u.cost>=1000);
 g=mg?'empl1':mortar?(u.cost>500?'empl4':'empl3'):heavy?(u.cost>1500?'empl12':'empl11'):u.cost>700?'empl8':u.cost>350?'empl6':'empl5';t=mg?'cannon':mortar?'cannon artillery':heavy?'cannon artillery heavyart':'cannon artillery';delay=mg?0:heavy?240:120;interval=mg?45:heavy?180:120;ai=['Class2','Cannon',mg?'MG':mortar?'Mortar':'Artillery'];
 }else {b='vehicles';const supply=/supply|ammo|fuel|wagen|wagon|limber|trailer/.test(x)&&!/engineer|transport/.test(x);g=supply?'supply1':'wheel1';t=supply?'vehicle supply':'vehicle';delay=0;interval=supply?60:90;ai=supply?['Class3','Vehicle','Unarmed','Supply']:['Class2','Vehicle','Unarmed','Transport']}
 return {b,g,t,delay,interval,ai};
}
for(const side of factions){
 const iText=set.read(prefix+'inf_'+side+'_ww1.set'),uText=set.read(prefix+'units_'+side+'_ww1.set'),meta=luaMeta(side);
 const infs=new Map();
 for(const line of clean(iText).split('\n')){let m=line.match(/^\s*\{\s*"([^"]+)"\s*\(\s*"([^"]+)"/);if(!m||!m[1].startsWith('mp/'))continue;let p=params(line);if(!p.cost||!Number.isFinite(Number(p.cost)))continue;let id=m[1].toLowerCase();if(!modBreeds.has(id))continue;infs.set(id,{id,macro:m[2],cost:Number(p.cost),side,year:Number(id.split('/')[2])});}
 let declarationsAdded=0; const ensureInf=lookup=>{if(infs.has(lookup))return true;if(!modBreeds.has(lookup))return false;let name=lookup.split('/').at(-1);let source=[...infs.values()].find(m=>m.id.endsWith('/'+name));let guess=/officer|(_off$)|commander/.test(name)?{macro:'inf_officer',cost:30}:/medic|sanitar/.test(name)?{macro:'inf_medic',cost:20}:/snip|sharpshoot/.test(name)?{macro:'inf_sniper',cost:45}:/crew|tankman|artilleryman|art_crew|pilot/.test(name)?{macro:'inf_tankman',cost:10}: /nco|sgt/.test(name)?{macro:'inf_tier1',cost:15}:{macro:'inf_tier1',cost:10};infs.set(lookup,{...guess,...source,id:lookup,side,year:Number(lookup.split('/')[2])});declarationsAdded++;return true};let records=[],dup=0;
 for(const b of blocks(uText)){
 let raw=b.s.match(/^\{\s*"([^"]+)"\s*\(\s*"([^"]+)"/),mac=b.s.match(/^\(\s*"([^"]+)"/);if(!raw&&!mac)continue;
 let macro=raw?raw[2]:mac[1];if(!defs.has(macro))continue;
 let p=params(b.s),year=Number(p.period),id=raw?raw[1]:(p.name?p.name+'('+side+')':'');
 if(!id||p.side!==side||!Number.isInteger(year)){issues.push({side,line:b.line,id,type:'invalid metadata'});continue}
 let unresolved=[];let content=defs.get(macro).replace(/%([a-zA-Z0-9_]+)/g,(_,k)=>{if(p[k]==null){unresolved.push(k);return '%'+k}return p[k].replace(/::+/g,':')});
 if(side==='fra')content=content.replace(/fra_(hussar_|chasseurs_a_pied_)?ciclistes/g,'fra_$1cyclistes').replace(/fra_crurassier_/g,'fra_curassier_');
 if(side==='bel')content=content.replace(/\b75mm_shneider_how_bel\b/g,'75mm_shneider_how');
 if(id==='squad_hejaz_expeditionary_brigade_1_con_15(tur)'&&unresolved.length===1&&unresolved[0]==='c3'){issues.push({side,line:b.line,id,type:'malformed duplicate, valid occurrence retained'});continue}
 if(unresolved.length){issues.push({side,line:b.line,id,type:'unresolved macro',params:unresolved});continue}
 if(/[%{}"]/.test(content)){issues.push({side,line:b.line,id,type:'unsafe content syntax'});continue}
 let people=0,invalid=[],refs=[],vehicles=[];
 for(const m of content.matchAll(/mp\/([^ ()]+?)(?= |$|\))/g)){
 let [bare,n='1']=m[0].split(':');const lookup=bare.toLowerCase();let count=Number(n);if(!ensureInf(lookup)||!Number.isInteger(count)||count<=0)invalid.push(m[0]);else {people+=count;refs.push(lookup)}}
 for(let word of content.split(/[()\s]+/).filter(Boolean)){if(word.startsWith('mp/'))continue;let name=word==='*'?id:word;vehicles.push(name);if(!allEntities.has(name.toLowerCase()))invalid.push(name)}
 if(invalid.length){issues.push({side,line:b.line,id,type:'missing reference',invalid});continue}
 const explicitCost=b.s.match(/\{cost\s+(\d+(?:\.\d+)?)\s*\}/); const cost=explicitCost?Number(explicitCost[1]):0;
 let u={id,macro,year,content,cost,people,refs,hasVehicle:vehicles.length>0,vehicles,cp:Number(p.cp)||0,cw:Number(p.cw)||1,side}; if(p.b&&['inf1','inf2','empl','vehicles','tanks'].includes(p.b))u.sourceButton=p.b;
 Object.assign(u,classification(u,meta.get(id)));
 records.push(u);
 }
 stats[side]={source:records.length,declarationsAdded,era:{}};
 for(const [era,years] of Object.entries(eras)){
 let selected=records.filter(u=>years.includes(u.year));
 if(!selected.some(u=>u.b==='inf1')){const target=years[Math.floor(years.length/2)];const nearest=[...new Set(records.filter(u=>u.b==='inf1').map(u=>u.year))].sort((a,b)=>Math.abs(a-target)-Math.abs(b-target))[0];selected=selected.concat(records.filter(u=>u.year===nearest));stats[side].era[era]={fallback:nearest};}
 let uniq=new Map();for(let u of selected){if(!uniq.has(u.id)||uniq.get(u.id).year<u.year)uniq.set(u.id,u);else dup++}
 selected=[...uniq.values()]; const families=new Map();let overlappingPruned=0;for(let u of selected){const stem=u.id.replace(/(_con_)(14|15|16|17|18)(?=_|\(|$)/g,'$1YEAR');if(stem===u.id){families.set('id:'+u.id,u);continue}const comp=u.content.replace(/(mp\/[^/]+\/)19(?:14|15|16|17|18)\//g,'$1YEAR/');const key=stem+'|'+comp+'|'+u.b+'|'+u.cost;if(!families.has(key)){families.set(key,u)}else{overlappingPruned++;if(families.get(key).year<u.year)families.set(key,u)}}selected=[...families.values()];
 const ordered=['inf1','inf2','empl','vehicles','tanks'];selected.sort((a,b)=>ordered.indexOf(a.b)-ordered.indexOf(b.b)||a.g.localeCompare(b.g,undefined,{numeric:true})||a.cost-b.cost||a.people-b.people||a.id.localeCompare(b.id));
 stats[side].era[era]={...stats[side].era[era],count:selected.length,overlapPruned:overlappingPruned,groups:Object.fromEntries(ordered.map(b=>[b,selected.filter(u=>u.b===b).length]))};
 if(!selected.some(u=>u.b==='inf1'))throw Error('No squads '+side+' '+era);
 let infantryRefs=new Set(selected.flatMap(u=>u.refs));let infOut='; Existing infantry breeds (not assets)\n';
 for(let ref of [...infantryRefs].sort()){let m=infs.get(ref);const cp=m.macro==='inf_tankman'?2:m.macro==='inf_sniper'?8:m.macro==='inf_medic'?3: m.macro==='inf_officer'?3:/[34]/.test(m.macro)?3:2;
 const cw=m.macro==='inf_officer'?10:m.macro==='inf_tankman'||m.macro==='inf_medic'?0.5:/[34]/.test(m.macro)?2:0.5;
 const tag=m.macro==='inf_officer'?' officer':m.macro==='inf_sniper'?' sniper':'';
 infOut+='{"'+m.id+'" {basic} {breed} {tags "'+era+' '+side+' infantry man'+tag+'"} {cp '+cp+'} {cw '+cw+'} {cost '+m.cost+'} {score '+(Math.round(m.cost*0.05*100)/100)+'}}\n';
 }
 let unitOut='; Vanilla-style purchase menus. Derived from TBOE Conquest roster.\\n'.replace('\\n','\n');
 let lua='Purchases["'+era+'.'+side+'"] = {\n  { Repeat = 0, Units = {\n';
 for(let u of selected){
 let baseCost=(['empl','vehicles','tanks'].includes(u.b)&&u.cost>500)?Math.round((500+450*Math.log1p((u.cost-500)/450))/5)*5:u.cost;
 if(baseCost!==u.cost){const s=stats[side].era[era];s.priceNormalized=(s.priceNormalized||0)+1;s.maxOldCost=Math.max(s.maxOldCost||0,u.cost);s.maxNewCost=Math.max(s.maxNewCost||0,baseCost)}
 let cp=u.hasVehicle?Math.max(u.cp,u.b==='tanks'?(u.g==='heavy1'?24:16):u.b==='empl'?(u.g==='empl12'?14:6):u.b==='vehicles'?4:0):0;
 let c=u.hasVehicle&&cp?'\n  {cp '+cp+'} {cw '+u.cw+'}':'';
 if(u.b==='inf1')c+='\n  {doctrine '+era+'_'+side+'_allround}';
 unitOut+='{"'+u.id+'"\n  {charge {delay '+u.delay+'} {interval '+u.interval+'}}\n  {content "'+u.content+'"}\n  {tags "all '+side+' '+era+' '+u.t+'"}\n  {group "'+u.g+'"} {button "'+u.b+'"}\n  {level 1} {cost '+baseCost+'} {squad_cost_factor 1} {round_multiple 5.0}'+c+'\n}\n';
 lua+='    { priority = 1.0, type = { '+u.ai.map(x=>JSON.stringify(x)).join(', ')+' }, unit = '+JSON.stringify(u.id)+' },\n';
 }
 lua+='  } }\n}\n';
 write('resource/set/multiplayer/units/ww1_skirmish/'+era+'/inf_'+side+'.set',infOut);
 write('resource/set/multiplayer/units/ww1_skirmish/'+era+'/units_'+side+'.set',unitOut);
 write('resource/script/multiplayer/units/'+side+'/'+era+'.'+side+'.lua',lua);
 }
 stats[side].duplicateWithinEras=dup;
}
function write(file,data){let p=path.join(out,file);fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,data,'utf8')}
for(let era of Object.keys(eras)){
 let f='; Separate WW1 skirmish roster, native engine era selector.\n';
 for(const side of factions)f+='(include "ww1_skirmish/'+era+'/inf_'+side+'.set")\n';
 for(const side of factions)f+='(include "ww1_skirmish/'+era+'/units_'+side+'.set")\n';
 write('resource/set/multiplayer/units/roster_'+era+'.set',f);
}
write('skirmish-validation.json',JSON.stringify({stats,issues,entities:allEntities.size},null,2));
const armyInc=set.read('set/multiplayer/games/presets/alliances_generic.inc').replace(/^\s*\{armies "usa"\}\s*$/m,'');
write('resource/set/multiplayer/games/presets/ww1_skirmish_alliances.inc',armyInc.replace('/interface/pages/multi/flag_entente','/interface/pages/multi/flag_allies').replace('/interface/pages/multi/flag_central_powers','/interface/pages/multi/flag_axis'));
const gameBase=zip(path.join(baseRes,'gamelogic.pak'));
for(const mode of ['battle_zones.set','ammunition.set','evacuation.set','frontlines.set']){
 const f='set/multiplayer/games/'+mode;
 const original=set.names.includes(f)?set.read(f):gameBase.read(f);
 write('resource/'+f,original.replace('presets/alliances_generic.inc','presets/ww1_skirmish_alliances.inc'));
}
gameBase.close();
console.log(JSON.stringify({stats,issues:issues.reduce((acc,x)=>(acc[x.type]=(acc[x.type]||0)+1,acc),{}),entities:allEntities.size},null,2));
set.close();scripts.close();



