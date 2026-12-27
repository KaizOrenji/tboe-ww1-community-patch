'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib');
const lab=process.argv[2]; if(!lab || !process.argv[3] || !process.argv[4]) throw Error("Usage: node generate-localization-v6.cjs BUILD_ROOT WORKSHOP_MOD GAME_ROOT");
const mod=process.argv[3];
const base=process.argv[4];
const out=path.join(lab,'localization-v6');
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
 const archive=path.join(base,'localizations',language+'.pak');
 if(fs.existsSync(archive)){const z=zip(archive);try{for(const n of z.names.filter(n=>n.includes('/interface/text/desc/')&&n.endsWith(ext)))add(z.read(n),'base:'+n)}finally{z.close()}}
 // Resolve mod and existing patch filename overrides exactly before loading.
 const dir=path.join(mod,'localizations',language),pdir=path.join(lab,'package','localizations',language);let effective=new Map();
 for(const f of walk(dir).filter(f=>f.endsWith(ext)))effective.set(path.relative(dir,f).toLowerCase(),f);
 for(const f of walk(pdir).filter(f=>f.endsWith(ext)&&!/^desc_squad_ww1polish_v[56]\./i.test(path.basename(f))))effective.set(path.relative(pdir,f).toLowerCase(),f);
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
// Add-on catalogue IDs have their own curated locale catalogs (V10+); the foundational V6 generator must not duplicate them.
for(const id of targets.keys())if(/^squad_ww1polish_/.test(id))targets.delete(id);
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
function header(language){return 'msgid ""\nmsgstr ""\n'+['Project-Id-Version: TBOE Polish V6','Language: '+language,'MIME-Version: 1.0','Content-Type: text/plain; charset=UTF-8','Content-Transfer-Encoding: 8bit'].map(x=>poQuote(x+'\n')).join('\n')+'\n\n'}
function write(rel,data){const f=path.join(out,...rel.split('/'));fs.mkdirSync(path.dirname(f),{recursive:true});fs.writeFileSync(f,data,'utf8');return f}
const relative='interface/text/desc/desc_squad_ww1polish_v6';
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


// V6 locale codes correspond to the actual GoH language depot/archive names.
// https://store.steampowered.com/app/400750/ ; SteamDB depots 400752..400759, 2123893.
// Chinese uses ch (not zh-cn) and Ukrainian ua (not uk) in the game's directory layout.
// Steam/game loader selects localizations/<locale> automatically; no Steam config is rewritten.
const locales=['de','es','it','pl','ru','ua','tr','ch'];
const allLocales=['fr',...locales];
const headers={ch:'zh_CN',ua:'uk',fr:'fr',de:'de',es:'es',it:'it',pl:'pl',ru:'ru',tr:'tr'};
function readTable(file,columns){let arr=fs.readFileSync(path.join(__dirname,file),'utf8').replace(/^\uFEFF/,'').trim().split(/\r?\n/).filter(Boolean).map(l=>l.split('|'));if(arr.some(r=>r.length!==columns))throw Error('Invalid table width '+file);return arr}
const terms=readTable('terminology-v6.txt',9);
const termMap=new Map(terms.map(row=>[row[0].toLowerCase(),row.slice(1)]));
if(termMap.size!==terms.length)throw Error('Duplicate glossary terms');
const quoteRE=s=>s.replace(/[.*+?^\$\{\}()|[\]\\]/g,'\\$&');
const combined=new RegExp('\\b(?:'+[...termMap.keys()].sort((a,b)=>b.length-a.length).map(quoteRE).join('|')+')\\b','gi');
function translatedTitle(label,locale){
 let a=cleanLabel(label),count=0;
 const index=locales.indexOf(locale);
 a=a.replace(/\b(\d+)(?:st|nd|rd|th)\b/gi,(_,n)=>{
  count++;
  return locale==='ru'||locale==='ua'?n+'-й':locale==='ch'?'第'+n:locale==='es'?n+'.º':locale==='it'?n+'°':n+'.';
 });
 a=a.replace(combined,m=>{count++;return termMap.get(m.toLowerCase())[index]});
 return {label:a.trim()||cleanLabel(label),translated:count>0};
}
function writePO(language,rel,entries){let output=header(headers[language]||language)+entries.sort((a,b)=>a[0].localeCompare(b[0])).map(([k,v])=>'msgctxt '+poQuote(k)+'\nmsgid '+poQuote(v.english)+'\nmsgstr '+poQuote(v.translation)+'\n').join('\n');let parsed=pot(output,'output');
 if(parsed.length!==entries.length||new Set(parsed.map(x=>x.ctxt)).size!==entries.length||parsed.some(x=>!x.str?.trim()||/\?\?\?|\uFFFD/.test(x.str)))throw Error('Invalid localized output '+language+'/'+rel);
 return write('localizations/'+language+'/'+rel+'.po',output);
}
const localeReport={default:{availableVanillaArchive:true,contexts:coverage.length,generated: newEn.size,existing:coverage.length-newEn.size},fr:{availableVanillaArchive:fs.existsSync(path.join(base,'localizations','fr.pak')),contexts:coverage.length,generated:newFr.size,existing:coverage.length-newFr.size}};
const examplesIds=['squad_horse_double_con_14(fra)','squad_wagon_army_transp3_con_14(fra)','squad_hotchkiss_mle1914_1_con(fra)','squad_officer_1_con_14_fra(fra)'];
const exampleTranslations={default:{},fr:{}};
for(const id of examplesIds){let c=coverage.find(x=>x.id===id);if(c){exampleTranslations.default[id]=c.english;exampleTranslations.fr[id]=c.french}}
for(const loc of locales){
 const current=catalog(loc),currentCase=new Map([...current].map(([k,v])=>[k.toLowerCase(),v])),generated=[],found=new Map();
 let existing=0,reusedEntity=0,glossaryTranslated=0,properNameFallback=0,officialFallback=0; const archiveInstalled=fs.existsSync(path.join(base,'localizations',loc+'.pak'));
 for(const c of coverage){
  const existingLocal=current.get(c.context)||currentCase.get(c.context.toLowerCase());
  if(existingLocal?.str?.trim()&&!/\?\?\?|\uFFFD/.test(existingLocal.str)){existing++;found.set(c.context,existingLocal.str);continue}
  // When the official locale archive is absent, do not overwrite known vanilla contexts.
  // They will resolve from the official language pack when Steam installs it (or default English).
  if(!archiveInstalled&&en.get(c.context)?.source?.startsWith('base:')){officialFallback++;found.set(c.context,c.english);continue}
  let l;
  if(c.method.startsWith('existing entity label ')){
   let entityContext='desc/entity/'+c.method.substring('existing entity label '.length),entry=current.get(entityContext)||currentCase.get(entityContext.toLowerCase());
   if(entry?.str?.trim()&&!/\?\?\?|\uFFFD/.test(entry.str)){
    l=cleanLabel(entry.str);if(/\bconvoy\b/i.test(c.english)&&!/\bconvoy\b/i.test(entry.id))l+=' '+translatedTitle('Convoy',loc).label;
    const variant=c.english.match(/\(variant (\d+)\)/i);if(variant)l+=' ('+translatedTitle('variant',loc).label+' '+variant[1]+')';
    const y=c.english.match(/\((191[4-8])\)$/);if(y&&!l.includes('('+y[1]+')'))l+=' ('+y[1]+')';
    reusedEntity++;
   }
  }
  if(!l){let t=translatedTitle(c.english,loc);l=t.label;if(t.translated)glossaryTranslated++;else properNameFallback++}
  if(!l||/\?\?\?|\uFFFD/.test(l)||/^squad_/i.test(l)||(/[_()]/.test(c.id)&&l===c.id))throw Error('Invalid generated label '+loc+' '+c.context+': '+l);
  if(current.has(c.context)&&/\?\?\?|\uFFFD/.test(current.get(c.context).str||''))throw Error('Invalid existing language key requires manual review '+loc+' '+c.context);
  generated.push([c.context,{english:c.english,translation:l}]);found.set(c.context,l);
 }
 if(found.size!==coverage.length||generated.length+existing+officialFallback!==coverage.length)throw Error('Locale coverage mismatch '+loc);
 writePO(loc,relative,generated);
 localeReport[loc]={availableVanillaArchive:fs.existsSync(path.join(base,'localizations',loc+'.pak')),contexts:found.size,generated:generated.length,existing,reusedEntity,glossaryTranslated,properNameFallback,officialFallback};
 exampleTranslations[loc]={};
 for(const id of examplesIds){const k='desc/squad/'+id;if(found.has(k))exampleTranslations[loc][id]=found.get(k)}
}
// Lobby period names and alliance/country labels; align all translations with the exact English msgid.
const lobbyRows=readTable('lobby-v6.txt',11),lobbyKeys=new Map(lobbyRows.map(row=>[row[0],row]));
if(lobbyKeys.size!==lobbyRows.length)throw Error('Duplicate lobby key');
const originalLobbyFile=path.join(mod,'localizations','default','interface','text','dlg_mp_tboe.pot');
const originalLobby=fs.readFileSync(originalLobbyFile,'utf8');
const parsedLobby=pot(originalLobby,originalLobbyFile);
const checkLobby=[...originalLobby.matchAll(/^msgctxt /gm)].length;
if(parsedLobby.length!==checkLobby)throw Error('Unparsed original lobby context');
const effectiveLobby=new Map(parsedLobby.map(e=>[e.ctxt,e.id]));
for(const row of lobbyRows)effectiveLobby.set(row[0],row[1]);
const lobbyPOT=header('en')+[...effectiveLobby].map(([k,v])=>'msgctxt '+poQuote(k)+'\nmsgid '+poQuote(v)+'\nmsgstr ""\n').join('\n');
if(pot(lobbyPOT,'lobbyPOT').length!==effectiveLobby.size)throw Error('Lobby POT coverage');
write('localizations/default/interface/text/dlg_mp_tboe.pot',lobbyPOT);
function replacePOKey(raw,key,english,translation){
 const quoted='"(?:\\\\.|[^"\\\\])*"';
 const re=new RegExp('^msgctxt '+quoteRE(poQuote(key))+'\\r?\\nmsgid '+quoted+'(?:\\r?\\n'+quoted+')*\\r?\\nmsgstr '+quoted+'(?:\\r?\\n'+quoted+')*','gm');
 const matches=[...raw.matchAll(re)];
 const replacement='msgctxt '+poQuote(key)+'\nmsgid '+poQuote(english)+'\nmsgstr '+poQuote(translation);
 if(matches.length>1)throw Error('Duplicate base lobby context '+key);
 return matches.length===1?raw.replace(re,()=>replacement):raw.trimEnd()+'\n\n'+replacement+'\n';
}
const doctrineFile=path.join(lab,'package','localizations','default','interface','text','doctrines_ww1polish.pot');
const doctrines=pot(fs.readFileSync(doctrineFile,'utf8'),doctrineFile).filter(x=>x.ctxt.startsWith('mp/lobby/doctrine/'));
const doctrineNames={fr:['Polyvalente','Liste générale de la Première Guerre mondiale.'],de:['Allround','Allgemeine Einheitenliste des Ersten Weltkriegs.'],es:['Polivalente','Plantilla general de la Primera Guerra Mundial.'],it:['Polivalente','Reparti generici della Prima guerra mondiale.'],pl:['Uniwersalna','Ogólny zestaw jednostek I wojny światowej.'],ru:['Универсальная','Общий набор войск Первой мировой войны.'],ua:['Універсальна','Загальний набір військ Першої світової війни.'],tr:['Çok yönlü','I. Dünya Savaşı genel birlik listesi.'],ch:['通用','第一次世界大战通用部队编制。']};
if(!doctrines.length||doctrines.some(x=>!['All-round','General-purpose WW1 roster.'].includes(x.id)))throw Error('Unexpected doctrine labels');
for(const loc of allLocales){
 const idx=allLocales.indexOf(loc)+2,entries=lobbyRows.map(r=>[r[0],{english:r[1],translation:r[idx]}]);
 let baseLobby=null;const archive=path.join(base,'localizations',loc+'.pak');
 if(fs.existsSync(archive)){const z=zip(archive);try{const p=loc+'/interface/text/dlg_mp.po';if(z.names.includes(p))baseLobby=z.read(p)}finally{z.close()}}
 if(baseLobby){
  let raw=baseLobby;
  for(const [k,v] of entries)raw=replacePOKey(raw,k,v.english,v.translation);
  let entriesParsed=new Map(pot(raw,'lobby').map(e=>[e.ctxt,e]));
  for(const [k,v] of entries){let e=entriesParsed.get(k);if(!e||e.id!==v.english||e.str!==v.translation)throw Error('Lobby validation mismatch '+loc+' '+k)}
  write('localizations/'+loc+'/interface/text/dlg_mp.po',raw);
  localeReport[loc].lobbyMode='base catalog preserved + modified only WW1 labels';
 }else{
  writePO(loc,'interface/text/dlg_mp_tboe',entries);
  localeReport[loc].lobbyMode='mod-specific localization overlay (base archive not installed)';
 }
 localeReport[loc].lobbyContexts=entries.length;
 const dEntries=doctrines.map(e=>[e.ctxt,{english:e.id,translation:doctrineNames[loc][e.id==='All-round'?0:1]}]);
 writePO(loc,'interface/text/doctrines_ww1polish',dEntries);
 localeReport[loc].doctrineContexts=dEntries.length;
}
localeReport.default.lobbyContexts=effectiveLobby.size;
localeReport.default.doctrineContexts=doctrines.length;
const finalReport={...stats,localeCount:10,localeFolders:['default','fr','de','es','it','pl','ru','ua','tr','ch'],localeReport,glossaryTerms:terms.length,lobbyContexts:lobbyRows.length,doctrineContexts:doctrines.length,exampleTranslations,localeSources:{steamStore:'https://store.steampowered.com/app/400750/',french:'https://steamdb.info/depot/400752/',italian:'https://steamdb.info/depot/400753/',german:'https://steamdb.info/depot/400754/',spanish:'https://steamdb.info/depot/400755/',russian:'https://steamdb.info/depot/400756/',simplifiedChinese:'https://steamdb.info/depot/400757/',ukrainian:'https://steamdb.info/depot/400758/',polish:'https://steamdb.info/depot/400759/',turkish:'https://steamdb.info/depot/2123893/'},notes:'Native locale folders are selected by the game. Existing translations are preserved when installed locale archives are available. Generic WW1 terms are translated deterministically; model and historical proper names are preserved. Other locale archives not present here; actual runtime switching is not tested.'};
write('validation.json',JSON.stringify(finalReport,null,2));
console.log(JSON.stringify({localeCount:10,localeReport,glossaryTerms:terms.length,lobbyContexts:lobbyRows.length,doctrineContexts:doctrines.length,exampleTranslations},null,2));

