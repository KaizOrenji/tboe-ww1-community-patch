'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib');
const lab=process.argv[2]; if(!lab || !process.argv[3] || !process.argv[4]) throw Error("Usage: node generate-localization-v5.cjs BUILD_ROOT WORKSHOP_MOD GAME_ROOT");
const mod=process.argv[3];
const base=process.argv[4];
const out=path.join(lab,'localization-v5');
function zip(file){
 const f=fs.openSync(file,'r'),length=fs.fstatSync(f).size;
 const get=(offset,n)=>{let b=Buffer.alloc(n);if(fs.readSync(f,b,0,n,offset)!==n)throw Error('short read');return b};
 const tail=get(Math.max(length-65557,0),Math.min(length,65557));let i=tail.lastIndexOf(Buffer.from([0x50,0x4b,5,6]));if(i<0)throw Error('EOCD '+file);
 let count=tail.readUInt16LE(i+10),off=tail.readUInt32LE(i+16),size=tail.readUInt32LE(i+12);
 if(off===0xffffffff||size===0xffffffff||count===0xffff){let loc=length-tail.length+i-20;let p=get(loc,20);if(p.readUInt32LE(0)!==0x07064b50)throw Error('zip64');let h=get(Number(p.readBigUInt64LE(8)),56);count=Number(h.readBigUInt64LE(32));size=Number(h.readBigUInt64LE(40));off=Number(h.readBigUInt64LE(48));}
 let cd=get(off,size),entries=new Map();i=0;
 for(let j=0;j<count;j++){if(cd.readUInt32LE(i)!==0x02014b50)throw Error('central directory '+file);let n=cd.readUInt16LE(i+28),x=cd.readUInt16LE(i+30),c=cd.readUInt16LE(i+32);let name=cd.subarray(i+46,i+46+n).toString('utf8').replace(/\\/g,'/');let len=cd.readUInt32LE(i+20),loc=cd.readUInt32LE(i+42);if(len===0xffffffff||loc===0xffffffff){let k=i+46+n,end=k+x;while(k<end){let code=cd.readUInt16LE(k),sz=cd.readUInt16LE(k+2);if(code===1){let p=k+4;if(cd.readUInt32LE(i+24)===0xffffffff)p+=8;if(len===0xffffffff){len=Number(cd.readBigUInt64LE(p));p+=8}if(loc===0xffffffff)loc=Number(cd.readBigUInt64LE(p));break}k+=4+sz}}
 entries.set(name,{loc,len,method:cd.readUInt16LE(i+10)});i+=46+n+x+c}
 return {names:[...entries.keys()],read(name){let e=entries.get(name);if(!e)throw Error('missing '+name);let h=get(e.loc,30);let b=get(e.loc+30+h.readUInt16LE(26)+h.readUInt16LE(28),e.len);return (e.method===0?b:e.method===8?zlib.inflateRawSync(b):(()=>{throw Error('compression '+e.method)})()).toString('utf8').replace(/^\uFEFF/,'')},close(){fs.closeSync(f)}}
}
function walk(dir){if(!fs.existsSync(dir))return [];let a=[];for(const e of fs.readdirSync(dir,{withFileTypes:true})){let q=path.join(dir,e.name);if(e.isDirectory())a.push(...walk(q));else a.push(q)}return a}
function pot(s,source){
 let arr=[],item={},field=null;
 const flush=()=>{if(item.ctxt&&item.id)arr.push({...item,source});item={};field=null};
 const decode=q=>{try{return JSON.parse(q)}catch{return q.slice(1,-1).replace(/\\n/g,'\n').replace(/\\"/g,'"').replace(/\\\\/g,'\\')}};
 for(const raw of s.replace(/^\uFEFF/,'').split(/\r?\n/)){
  const l=raw.trim(); if(!l){flush();continue}
  const m=l.match(/^(msgctxt|msgid|msgstr)\s+("(?:\\.|[^"\\])*")$/);
  if(m){let k=m[1]==='msgctxt'?'ctxt':m[1]==='msgid'?'id':'str';if(k==='ctxt'&&item.ctxt)flush();field=k;item[k]=decode(m[2]);continue}
  if(field&&/^"(?:\\.|[^"\\])*"$/.test(l))item[field]+=decode(l);
 }
 flush();return arr
}
function catalog(language){
 const ext=language==='default'?'.pot':'.po';let cat=new Map();
 function add(raw,src){for(const e of pot(raw,src)){if(!/^desc\/(squad|entity)\//.test(e.ctxt))continue;if(language==='default'&&e.id.trim())cat.set(e.ctxt,e);else if(language!=='default'&&e.str?.trim())cat.set(e.ctxt,e)}}
 const z=zip(path.join(base,'localizations',language+'.pak'));
 try{for(const n of z.names.filter(n=>n.includes('/interface/text/desc/')&&n.endsWith(ext)))add(z.read(n),'base:'+n)}
 finally{z.close()}
 // Resolve mod and existing patch filename overrides exactly before loading.
 const dir=path.join(mod,'localizations',language),pdir=path.join(lab,'package','localizations',language);let effective=new Map();
 for(const f of walk(dir).filter(f=>f.endsWith(ext)))effective.set(path.relative(dir,f).toLowerCase(),f);
 for(const f of walk(pdir).filter(f=>f.endsWith(ext)&&!path.basename(f).startsWith('desc_squad_ww1polish_v5.')))effective.set(path.relative(pdir,f).toLowerCase(),f);
 for(const f of effective.values())add(fs.readFileSync(f,'utf8'),f);
 return cat
}
const en=catalog('default'),fr=catalog('fr');
const encase=new Map([...en].map(([k,v])=>[k.toLowerCase(),v])),frcase=new Map([...fr].map(([k,v])=>[k.toLowerCase(),v]));
const getEn=k=>en.get(k)||encase.get(k.toLowerCase());
const getFr=k=>fr.get(k)||frcase.get(k.toLowerCase());
function csv(s){let rows=[],r=[],v='',q=false;for(let i=0;i<s.length;i++){let c=s[i];if(c==='"'){if(q&&s[i+1]==='"'){v+='"';i++}else q=!q}
 else if(!q&&c===','){r.push(v);v=''}else if(!q&&c==='\n'){r.push(v.replace(/\r$/,''));rows.push(r);r=[];v=''}else v+=c}
 if(v||r.length){r.push(v.replace(/\r$/,''));rows.push(r)}let hdr=rows.shift().map(x=>x.replace(/^\uFEFF/,''));return rows.filter(r=>r.length===hdr.length).map(r=>Object.fromEntries(hdr.map((h,i)=>[h,r[i]])))}
const manifest=csv(fs.readFileSync(path.join(lab,'conquest','research_manifest.csv'),'utf8'));
const targets=new Map();
for(const m of manifest){
 if(!['Ready','AI-only'].includes(m.AssetStatus))continue;
 targets.set(m.ID,{...m,conquest:true,research:m.AssetStatus==='Ready',skirmish:false,vehicles:[]})
}
const set=zip(path.join(mod,'resource','set.pak'));
const factionCodes=['aus','bel','bul','eng','fra','ger','ita','rus','srb','tur'];
function clean(s){return s.replace(/"(?:\\.|[^"\\])*"|;[^\r\n]*/g,m=>m[0]===';'?' '.repeat(m.length):m)}
const entryRe=/^[ \t]*(?:\{"(?<direct>[^"\r\n]+)"|\("(?<macro>[^"\r\n]+)"[^\r\n]*?\bname\((?<name>[^)\r\n]+)\))/gm;
for(const f of factionCodes){
 const rel='set/multiplayer/units/conquest/units_'+f+'_ww1.set',patched=path.join(lab,'conquest','patch','resource',...rel.split('/'));
 const text=clean(fs.existsSync(patched)?fs.readFileSync(patched,'utf8'):set.read(rel));
 const rows=[...text.matchAll(entryRe)];
 for(let i=0;i<rows.length;i++){let m=rows[i],body=text.slice(m.index,rows[i+1]?.index??text.length);let side=body.match(/\bside\(([^)]+)\)/)?.[1]||f;let id=m.groups.direct||m.groups.name+'('+side+')';let t=targets.get(id);if(!t)continue;
 const vids=[...body.matchAll(/(?<!\w)vehicle\d*\(([^)\r\n]+)\)/g)].map(x=>x[1]);
 if(!t.vehicles.length&&vids.length)t.vehicles=vids;
 if(m.groups.direct&&/^(vehicle\d*|emplacement)$/.test(t.Macro))t.entity=true;
 }
}
set.close();
const skroot=path.join(lab,'package','resource','set','multiplayer','units','ww1_skirmish');
for(const f of walk(skroot).filter(f=>/^units_[a-z]+\.set$/.test(path.basename(f)))){
 const side=path.basename(f).match(/units_(\w+)\.set/)[1],text=clean(fs.readFileSync(f,'utf8')),rows=[...text.matchAll(/^[ \t]*\{"([^"\r\n]+)"/gm)];
 for(let i=0;i<rows.length;i++){let m=rows[i],id=m[1],block=text.slice(m.index,rows[i+1]?.index??text.length),t=targets.get(id);
 if(!t){let year=+(block.match(/\bmp\/\w+\/(191[4-8])\//)?.[1]||id.match(/_con_(1[4-8])(?:_|[()]|$)/)?.[1]||0);if(year&&year<100)year+=1900;
 let content=block.match(/\{content\s+"([^"]+)"/)?.[1]||'',veh=content.replace(/mp\/[^ )]+/g,'').replace(/[()*]/g,'').trim().split(/\s+/).filter(Boolean);
 t={ID:id,Name:id.replace(/\([^)]+\)$/,''),Faction:side,Year:year,Category:'',Kind:'direct',Macro:'',Variant:0,conquest:false,research:false,skirmish:true,vehicles:veh,entity:!id.startsWith('squad_')&&content.startsWith('*')};targets.set(id,t)}
 t.skirmish=true;
 }
}
const countries={aus:'Austro-Hungarian',bel:'Belgian',bul:'Bulgarian',eng:'British',fra:'French',ger:'German',ita:'Italian',rus:'Russian',srb:'Serbian',tur:'Ottoman',can:'Canadian',usa:'American',an:'ANZAC',anzac:'ANZAC',ind:'Indian'};
const words={inf:'Infantry',reg:'Regiment',batt:'Battalion',bat:'Battalion',mg:'MG',medic:'Medic',nco:'NCO',hq:'HQ',rifle:'Rifle',gren:'Grenade',how:'Howitzer',h:'Horse-drawn',convoy:'Convoy',ligh:'Light',rsv:'Reserve',autorifle:'Automatic Rifle',scf:'',con:'',mle:'Mle',mk:'Mk.',mm:'mm',cm:'cm',pd:'pdr',eng:'British',ger:'German',fra:'French',aus:'Austro-Hungarian',ita:'Italian',rus:'Russian',srb:'Serbian',tur:'Ottoman',bel:'Belgian',bul:'Bulgarian',can:'Canadian',ind:'Indian',an:'ANZAC',anzac:'ANZAC',prus:'Prussian',serb:'Serbian',ottoman:'Ottoman',wz:'Wz.',vz:'Vz.',koi:'',ww1:'',aa:'AA',at:'AT',squad:'Squad',gun:'Gun',crew:'Crew',flam:'Flamethrower',sup:'Supply',ammo:'Ammunition',transp:'Transport',mtr:'Mortar',rfl:'Rifle',cmp:'Company',sturm:'Sturm',landwehr:'Landwehr',jager:'Jäger',jagers:'Jäger',grenadier:'Grenadier',schutzen:'Schützen',schuetzen:'Schützen',kurassier:'Kürassier',curassier:'Cuirassier',crurassier:'Cuirassier',cyclistes:'Cyclistes',ciclistes:'Cyclistes',shneider:'Schneider',canon:'Canon',cannon:'Gun',berliet:'Berliet',fiat15:'Fiat 15'};
function normalizeID(t){
 let n=t.ID.replace(/\([^)]+\)$/,'').replace(/^squad_/i,'').replace(/^(191[4-8])_/,'').replace(/_con(?:quest)?_(1[4-8])(?=_|$)/gi,'').replace(/_con(?:quest)?(?=_|$)/gi,'').replace(/_(aus|bel|bul|eng|fra|ger|ita|rus|srb|tur|can|usa)$/i,'').replace(/_(ww1|polish)(?=_|$)/ig,'');
 let variant='';
 if(t.ID.startsWith('squad_')&&t.Variant&&+t.Variant>0&&n.endsWith('_'+t.Variant)){n=n.slice(0,-String(t.Variant).length-1);variant=' (variant '+t.Variant+')'}
 let out=n.split('_').filter(Boolean).map(tok=>{let k=tok.toLowerCase();return words[k]??countries[k]??(tok.charAt(0).toUpperCase()+tok.slice(1))}).filter(Boolean).join(' ');
 out=out.replace(/\b(\d+)\s+(Mm|mm|Cm|cm)\b/g,'$1 $2').replace(/\b([1-9]\d*)(th|st|nd|rd)\b/gi,(x,n)=>n+([11,12,13].includes(+n%100)?'th':({1:'st',2:'nd',3:'rd'}[+n%10]||'th')));
 if(!out)out='Unit';
 return out+variant;
}
function cleanLabel(x){return x.replace(/<[^>]+>/g,'').replace(/\s+/g,' ').trim()}
function appendYear(label,t){
 const y=+t.Year;
 if(t.ID.startsWith('squad_')&&y>=1914&&y<=1918&&!new RegExp('\\('+y+'\\)').test(label))return label+' ('+y+')';
 return label
}
const exactAlias=[
 [/^squad_horse_double/i,'Two-horse team','Attelage de deux chevaux'],
 [/^squad_horse_wild_support/i,'Supply horse','Cheval de ravitaillement'],
 [/^squad_wagon_army_transp/i,'Army transport wagon','Chariot de transport militaire'],
 [/^squad_wagon_army_small_supply/i,'Supply wagon','Chariot de ravitaillement'],
 [/^squad_inf_crate/i,'Infantry supply crate','Caisse de ravitaillement d’infanterie'],
 [/^squad_cart_double_ammo/i,'Large ammunition cart','Grand chariot de munitions'],
 [/^squad_cart_ammo/i,'Ammunition cart','Chariot de munitions'],
 [/^squad_caisson_shell/i,'Artillery ammunition caisson','Caisson de munitions'],
 [/^squad_limber/i,'Artillery limber','Avant-train d’artillerie']
];
function derive(t){
 let obvious=exactAlias.find(x=>x[0].test(t.ID));
 if(obvious)return {english:appendYear(obvious[1],t),french:appendYear(obvious[2],t),method:'specific unit-name alias'};
 // Explicit vehicle composites reuse the localized label for their actual entity.
 if(t.Kind==='direct'||t.entity){
  let candidates=t.vehicles.filter(v=>!/^mp\//.test(v));
  if(t.ID.match(/convoy/i))candidates=candidates.filter(v=>!/(horse|limber|wagon|cart|caisson)/i.test(v)).concat(candidates);
  if(!t.ID.startsWith('squad_'))candidates=[t.ID,...candidates];
  for(const v of candidates){let key='desc/entity/'+v,entry=getEn(key);if(!entry)continue;
   let label=cleanLabel(entry.id),translated=getFr(key)?.str;
   if(/convoy/i.test(t.ID)&&!/convoy/i.test(label)){label+=' convoy';if(translated)translated+=' (convoi)'}
   if(t.ID.startsWith('squad_')&&+t.Variant>1&&!/variant/.test(label)){label+=' (variant '+t.Variant+')';if(translated)translated+=' (variante '+t.Variant+')'}
   return {english:appendYear(label,t),french:translated?appendYear(cleanLabel(translated),t):null,method:'existing entity label '+v}
  }
 }
 return {english:appendYear(normalizeID(t),t),french:null,method:'readable roster identifier'}
}

// Conservative French localization: transform generic terms, keep historical proper names/designations.
function translate(label){
 let a=cleanLabel(label);
 // More natural reordering for the most common regiment labels.
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\s+Infantry Regiment\b/gi,(_,n)=>n+(n==='1'?'er':'e')+' régiment d’infanterie');
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\s+Infantry Battalion\b/gi,(_,n)=>n+(n==='1'?'er':'e')+' bataillon d’infanterie');
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\s+Reserve Regiment\b/gi,(_,n)=>n+(n==='1'?'er':'e')+' régiment de réserve');
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\s+Reserve Battalion\b/gi,(_,n)=>n+(n==='1'?'er':'e')+' bataillon de réserve');
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\b/gi,(_,n)=>n+(n==='1'?'er':'e'));
 const replacements=[
  ['Austro-Hungarian ',''],['Austrian ',''],['Belgian ',''],['Bulgarian ',''],['British ',''],['French ',''],['German ',''],['Italian ',''],['Russian ',''],['Serbian ',''],['Ottoman ',''],['American ',''],
  ['Two Work Horses Puller','Attelage de deux chevaux'],['Two-horse Team','Attelage de deux chevaux'],['Small Army Transport Wagon','Petit chariot de transport militaire'],['Army Transport Wagon','Chariot de transport militaire'],['Small Supply Wagon','Petit chariot de ravitaillement'],['Army Supply Wagon','Chariot de ravitaillement militaire'],['Infantry Supply Crate','Caisse de ravitaillement d’infanterie'],['Artillery Ammunition Caisson','Caisson de munitions d’artillerie'],['Artillery Limber','Avant-train d’artillerie'],['Ammunition Cart','Chariot de munitions'],['Supply Wagon','Chariot de ravitaillement'],['Supply Horse','Cheval de ravitaillement'],
  ['Armoured Car','Automitrailleuse'],['Armored Car','Automitrailleuse'],['Armoured Train','Train blindé'],['Anti-aircraft Gun','Canon antiaérien'],['Anti-tank Gun','Canon antichar'],['Anti-Air Gun','Canon antiaérien'],['Infantry Gun','Canon d’infanterie'],['Light Field Gun','Canon léger de campagne'],['Heavy Field Gun','Canon lourd de campagne'],['Field Gun','Canon de campagne'],['Mountain Gun','Canon de montagne'],['Railway Gun','Canon sur voie ferrée'],['Machine Gun','Mitrailleuse'],['Machinegun','Mitrailleuse'],['MG Crew','Équipe de mitrailleuse'],['Mortar Crew','Équipe de mortier'],['Artillery Crew','Équipe d’artillerie'],['Tank Crew','Équipage de char'],['Automatic Rifle Section','Section de fusiliers-mitrailleurs'],['Rifle Grenade Section','Section de grenadiers'],['Rifle Grenade','Grenade à fusil'],['Rifle Section','Section de fusiliers'],['Bombers Section','Section de grenadiers'],['Reconnaissance Section','Section de reconnaissance'],['Assault Section','Section d’assaut'],['Infantry Section','Section d’infanterie'],['Infantry Regiment','Régiment d’infanterie'],['Infantry Battalion','Bataillon d’infanterie'],['Infantry Brigade','Brigade d’infanterie'],['Infantry Division','Division d’infanterie'],['Cavalry Regiment','Régiment de cavalerie'],['Cavalry Battalion','Bataillon de cavalerie'],['Reserve Regiment','Régiment de réserve'],['Reserve Battalion','Bataillon de réserve'],['Reserve Division','Division de réserve'],['Mountain Infantry','Infanterie de montagne'],['Light Infantry','Infanterie légère'],['Marine Infantry','Infanterie de marine'],['Marine Recruits','Recrues de marine'],['Army Group','Groupe d’armées'],['Command Group','Groupe de commandement'],['Command Squad','Escouade de commandement'],['Headquarters','État-major'],['Platoon HQ','Commandement de section'],['Company HQ','Commandement de compagnie'],['Medical Squad','Escouade médicale'],['Engineer Squad','Escouade du génie'],['Signal Corps','Transmissions'],['Signal Team','Équipe de transmission'],['Supply Squad','Escouade de ravitaillement'],['Flamethrower Team','Équipe de lance-flammes'],['Recon Team','Équipe de reconnaissance'],['Sniper Team','Équipe de tireurs d’élite'],
  ['Canadian','Canadien'],['Indian','Indien'],['Prussian','Prussien'],['Scottish','Écossais'],['Irish','Irlandais'],['Morocco','Maroc'],['Polish','Polonais'],['Czech','Tchèque'],['Latvian','Letton'],['Ukrainian','Ukrainien'],['Turkish','Turc'],['Volunteer','Volontaire'],['Volunteers','Volontaires'],['Grenadiers','Grenadiers'],['Grenadier','Grenadier'],['Sky','Aérien'],['Observer','Observateur'],['Observation','Observation'],['Reconnaissance','Reconnaissance'],['Recon','Reconnaissance'],['Scout','Éclaireur'],['Scouts','Éclaireurs'],['Sharpshooter','Tireur d’élite'],['Sniper','Tireur d’élite'],['Sapper','Sapeur'],['Sappers','Sapeurs'],['Officer','Officier'],['Officers','Officiers'],['NCO','Sous-officier'],['HQ','État-major'],['Command','Commandement'],['Medic','Infirmier'],['Medics','Infirmiers'],['Doctor','Médecin'],['Engineers','Génie'],['Engineer','Génie'],['Armour','Blindés'],['Armor','Blindés'],['Infantry','Infanterie'],['Regiment','Régiment'],['Battalion','Bataillon'],['Brigade','Brigade'],['Division','Division'],['Company','Compagnie'],['Platoon','Section'],['Squad','Escouade'],['Section','Section'],['Team','Équipe'],['Corps','Corps'],['Cavalry','Cavalerie'],['Dragoons','Dragons'],['Hussars','Hussards'],['Hussar','Hussard'],['Lancers','Lanciers'],['Reserve','Réserve'],['Reservists','Réservistes'],['Recruits','Recrues'],['Guard','Garde'],['Guards','Gardes'],['Artillery','Artillerie'],['Ammunition','Munitions'],['Supply','Ravitaillement'],['Transport','Transport'],['Armoured','Blindé'],['Armored','Blindé'],['Convoy','Convoi'],['Horse-drawn','Hippomobile'],['Horse','Cheval'],['Horses','Chevaux'],['Wagon','Chariot'],['Cart','Charrette'],['Crate','Caisse'],['Limber','Avant-train'],['Caisson','Caisson'],['Light','Léger'],['Heavy','Lourd'],['Medium','Moyen'],['Field','Campagne'],['Mountain','Montagne'],['Railway','Ferroviaire'],['Howitzer','Obusier'],['Mortar','Mortier'],['Gun','Canon'],['Cannon','Canon'],['MG','Mitrailleuse'],['AT','Antichar'],['AA','Antiaérien'],['Flamethrower','Lance-flammes'],['Rifle','Fusil'],['Grenade','Grenade'],['Automatic','Automatique'],['Tank','Char'],['Crew','Équipage'],['Pilot','Pilote'],['Aircraft','Avion'],['Aviation','Aviation'],['Plane','Avion'],['Fighter','Chasseur'],['Bomber','Bombardier'],['Bombers','Bombardiers'],['Bomb','Bombe'],['Rocket','Roquette'],['Shield','Bouclier'],['Wheel','Roue'],['Base','Sur affût'],['Wounded','Blessés'],['variant','variante']
 ];
 for(const [from,to] of replacements){
  const quote=from.replace(/[.*+?^\$\{\}()|[\]\\]/g,'\\$&');
  // Initial adjective prefixes can be dropped because GoH displays the nation separately.
  if(from.endsWith(' ')){a=a.replace(new RegExp('^'+quote,'i'),to)}
  else a=a.replace(new RegExp('\\b'+quote+'\\b','gi'),to);
 }
 a=a.replace(/\s+/g,' ').trim();
 return a||cleanLabel(label)||'Unité';
}
const missing=[],translations=[],coverage=[],badExisting=[];
const newEn=new Map(),newFr=new Map();
function targetKey(t,ctx,prefer){
 const original=en.get(ctx),fallback=getEn(ctx);
 let d;
 if(original&&original.id&&!/\?\?\?/.test(original.id)){d={english:original.id,french:null,method:'existing original/default context'}}
 else if(original&&/\?\?\?/.test(original.id)){badExisting.push({context:ctx,label:original.id,source:original.source});d={english:original.id,french:null,method:'bad existing context'};}
 else if(fallback){d={english:fallback.id,french:null,method:'existing case-variant context'}}
 else if(prefer)d=prefer;
 else d=derive(t);
 if(!d.english||!d.english.trim())throw Error('empty label '+ctx);
 if(!original){if(newEn.has(ctx))throw Error('duplicate output '+ctx); newEn.set(ctx,d.english);missing.push({id:t.ID,faction:t.Faction,context:ctx,english:d.english,method:d.method,research:t.research,skirmish:t.skirmish});}
 const frExisting=fr.get(ctx)||getFr(ctx);
 let french=frExisting?.str;
 let fmethod='existing French';
 if(!french||/\?\?\?/.test(french)){
  if(frExisting){badExisting.push({context:ctx,label:frExisting.str,source:frExisting.source});}
  french=d.french||translate(d.english);fmethod=d.french?'existing French entity/specific alias':'translated readable label';
  if(!frExisting){newFr.set(ctx,{english:d.english,french});translations.push({id:t.ID,context:ctx,faction:t.Faction,french,method:fmethod});}
 }
 coverage.push({id:t.ID,context:ctx,faction:t.Faction,research:t.research,skirmish:t.skirmish,english:d.english,french,method:d.method,fmethod});
 return d;
}
for(const t of [...targets.values()].sort((a,b)=>a.ID.localeCompare(b.ID))){
 const sq=targetKey(t,'desc/squad/'+t.ID);
 if(t.entity&&!t.ID.startsWith('squad_'))targetKey(t,'desc/entity/'+t.ID,derive(t));
}
function poQuote(s){return JSON.stringify(s).replace(/\u2028|\u2029/g,' ')}
function header(language){return 'msgid ""\nmsgstr ""\n'+['Project-Id-Version: TBOE Polish V5','Language: '+language,'MIME-Version: 1.0','Content-Type: text/plain; charset=UTF-8','Content-Transfer-Encoding: 8bit'].map(x=>poQuote(x+'\n')).join('\n')+'\n\n'}
function write(rel,data){const f=path.join(out,...rel.split('/'));fs.mkdirSync(path.dirname(f),{recursive:true});fs.writeFileSync(f,data,'utf8');return f}
const relative='interface/text/desc/desc_squad_ww1polish_v5';
const englishPot=header('en')+[...newEn].sort((a,b)=>a[0].localeCompare(b[0])).map(([k,v])=>'msgctxt '+poQuote(k)+'\nmsgid '+poQuote(v)+'\nmsgstr ""\n').join('\n');
const frenchPo=header('fr')+[...newFr].sort((a,b)=>a[0].localeCompare(b[0])).map(([k,v])=>'msgctxt '+poQuote(k)+'\nmsgid '+poQuote(v.english)+'\nmsgstr '+poQuote(v.french)+'\n').join('\n');
if(pot(englishPot,'output').length!==newEn.size||pot(frenchPo,'output').length!==newFr.size)throw Error('PO round-trip count mismatch');
for(const [k,v] of newEn){if(en.has(k)||!v.trim()||/\?\?\?/.test(v)||/^squad_/i.test(v))throw Error('invalid new EN '+k+' '+v)}
for(const [k,v] of newFr){if(fr.has(k)||!v.french.trim()||/\?\?\?/.test(v.french)||/^squad_/i.test(v.french))throw Error('invalid new FR '+k+' '+v.french);let effective=en.get(k)?.id||newEn.get(k);if(v.english!==effective)throw Error('msgid mismatch '+k)}
for(const t of targets.values()){const k='desc/squad/'+t.ID;if(!en.has(k)&&!newEn.has(k))throw Error('missing English '+k);if(!fr.has(k)&&!getFr(k)&&!newFr.has(k))throw Error('missing French '+k)}
if(badExisting.length)console.warn('Existing placeholder contexts: '+badExisting.length);
const p1=write('localizations/default/'+relative+'.pot',englishPot);
const p2=write('localizations/fr/'+relative+'.po',frenchPo);
write('missing-english-labels.json',JSON.stringify(missing,null,2));
write('french-translations.json',JSON.stringify(translations,null,2));
write('coverage.json',JSON.stringify(coverage,null,2));
const stats={targets:targets.size,conquestResearch:[...targets.values()].filter(x=>x.research).length,conquestAI:[...targets.values()].filter(x=>x.conquest&&!x.research).length,skirmish:[...targets.values()].filter(x=>x.skirmish).length,skirmishOnly:[...targets.values()].filter(x=>x.skirmish&&!x.conquest).length,requiredContexts:coverage.length,englishAdded:newEn.size,frenchAdded:newFr.size,englishExisting:coverage.length-newEn.size,frenchExisting:coverage.length-newFr.size,invalidExisting:badExisting.length,badExisting,sourceCatalogs:{english:en.size,french:fr.size},validation:'All active squad IDs have exact default context and French translation or existing matching French context; PO round-trip confirmed; no duplicate exact newly added contexts, empty labels, or ??? placeholders.'};
write('validation.json',JSON.stringify(stats,null,2));
console.log(JSON.stringify(stats,null,2));console.log(p1);console.log(p2);
for(const id of ['squad_horse_double_con_14(fra)','squad_wagon_army_transp3_con_14(fra)','squad_hotchkiss_mle1914_1_con(fra)'])console.log(coverage.find(x=>x.id===id));

