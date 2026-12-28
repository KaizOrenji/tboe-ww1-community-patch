'use strict';const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const base=process.argv[2],pkg=process.argv[3];if(!base||!pkg)throw Error('Usage: node verify-v33-french-labels.cjs V32_PACKAGE V33_PACKAGE');
const rel='localizations/fr/interface/text/desc/desc_squad_ww1polish_v6.po',iface='resource/interface.pak';

const decoder=new TextDecoder('utf-8',{fatal:true});
const roles={Officer:'Officier',Engineer:'Génie',Medic:'Infirmier'};
const nations={Russian:'russe',Russia:'russe',German:'allemand',British:'britannique',Belgian:'belge',Italian:'italien',Serbian:'serbe',Bulgarian:'bulgare',Ottoman:'ottoman',French:'français',Austrian:'autrichien',Algerian:'algérien',Moroccan:'marocain',Danish:'danois',Finnish:'finlandais',Prussian:'prussien',Tatar:'tatar',Czech:'tchèque',Polish:'polonais',Turkestani:'turkestanais',Latvian:'letton'};
function hash(p){const h=crypto.createHash('sha256'),fd=fs.openSync(p,'r'),buf=Buffer.alloc(1024*1024);try{for(;;){let n=fs.readSync(fd,buf,0,buf.length,null);if(!n)break;h.update(buf.subarray(0,n))}}finally{fs.closeSync(fd)}return h.digest('hex')}
function scan(root,dir=root,out=new Map()){for(const e of fs.readdirSync(dir,{withFileTypes:true})){const p=path.join(dir,e.name);if(e.isSymbolicLink())throw Error('Unexpected symlink '+e.name);if(e.isDirectory())scan(root,p,out);else if(e.isFile()){const r=path.relative(root,p).replace(/\\/g,'/'),st=fs.statSync(p);if(out.has(r))throw Error('Duplicate file '+r);out.set(r,{p,sha:hash(p),bytes:st.size,mtime:st.mtimeMs})}}return out}
const before=scan(base);if(before.size!==314||before.get(iface).sha!=='9a61429dc95afe8417be00b17e8cb66ae6925bcd23155244c652ab483777cd6b')throw Error('V32 base mismatch');
const changes=[],legacy=decoder.decode(fs.readFileSync(before.get(rel).p));
let countRole=0,countRegiment=0;
const block=/^msgctxt "([^"\r\n]+)"(\r?\n)msgid "([^"\r\n]*)"(\r?\n)msgstr "([^"\r\n]*)"/gm;
const translated=legacy.replace(block,(whole,ctx,nl,src,nl2,old)=>{
 let m=src.match(/^(Officer|Engineer|Medic) ([0-9]+) (Russian|German|British|Belgian|Italian|Serbian|Bulgarian|Ottoman|French|Austrian) \((19[0-9]{2})\)$/),next=null,reason=null;
 if(m&&ctx.startsWith('desc/squad/')){
  const [,r,num,faction,year]=m;
  if(old===roles[r]+' '+num+' '+faction+' ('+year+')'){
   next=roles[r]+' '+nations[faction]+' '+num+' ('+year+')';reason='exact common-role/faction pattern';countRole++;
  }
 }else{
  m=src.match(/^([0-9]+)(st|nd|rd|th) (Czecho|Siberian) Regiment ([0-9]+) Russian \((19[0-9]{2})\)$/);
  if(m&&ctx.startsWith('desc/squad/')){
   const [,n,,group,num,year]=m,ordinal=n==='1'?'1er':n+'e';
   if(old===ordinal+' '+group+' Régiment '+num+' Russian ('+year+')'){
    next=ordinal+' régiment '+(group==='Czecho'?'tchèque':'sibérien')+' - '+num+' (Russie, '+year+')';reason='exact regiment ordinal, variant number, faction and year';countRegiment++;
   }
  }
 }
 if(!next)return whole;
 changes.push({kind:'existing-msgstr',path:rel,context:ctx,msgid:src,before:old,after:next,reason});
 return 'msgctxt "'+ctx+'"'+nl+'msgid "'+src+'"'+nl2+'msgstr "'+next+'"';
});
const count=(s)=>[...s.matchAll(/^msgctxt "(.*?)"\r?$/gm)].length;
if(count(legacy)!==3186||count(translated)!==3186||countRole!==95||countRegiment!==33)throw Error('Unexpected legacy counts: '+JSON.stringify({countRole,countRegiment,contexts:count(legacy)}));
const rev=new Map(changes.map(r=>[r.context,r]));
const reverse=translated.replace(block,(whole,ctx,nl,src,nl2,old)=>{const r=rev.get(ctx);if(!r)return whole;if(old!==r.after||src!==r.msgid)throw Error('Reverse mismatch '+ctx);return 'msgctxt "'+ctx+'"'+nl+'msgid "'+src+'"'+nl2+'msgstr "'+r.before+'"'});
if(reverse!==legacy)throw Error('Legacy file changed beyond exact target blocks');
const frPrefix='localizations/fr/interface/text/desc/',defPrefix='localizations/default/interface/text/desc/',existingContexts=new Set();
for(const [p,v] of before){if(!p.startsWith(frPrefix)||!p.endsWith('.po'))continue;const s=decoder.decode(fs.readFileSync(v.p));for(const m of s.matchAll(/^msgctxt "([^"\r\n]+)"\r?$/gm))existingContexts.add(m[1])}
const additions=new Map(),newContexts=new Set();
for(const [p,v] of before){
 if(!p.startsWith(defPrefix)||!/^set_breed_mp_[a-z]{3}_19[0-9]{2}\.pot$/.test(path.basename(p)))continue;
 const s=decoder.decode(fs.readFileSync(v.p));
 const matches=[...s.matchAll(/^msgctxt "(desc\/human\/mp\/[^"\r\n]+)"\r?\nmsgid "(\[([^\]]+)\] Infantry \[Rifleman\] \((19[0-9]{2})\))"\r?\nmsgstr ""/gm)];
 if(matches.length===0)continue;
 const target=frPrefix+path.basename(p,'.pot')+'.po';if(before.has(target))throw Error('Missing-detail path already exists '+target);
 const entries=[];
 for(const m of matches){
  const [,ctx,src,faction,year]=m;if(!nations[faction])throw Error('Unknown source adjective '+faction);
  if(existingContexts.has(ctx)||newContexts.has(ctx))throw Error('Detail context collision '+ctx);
  const next="Fusilier d'infanterie "+nations[faction]+' ('+year+')';
  entries.push('msgctxt "'+ctx+'"\r\nmsgid "'+src+'"\r\nmsgstr "'+next+'"');
  changes.push({kind:'missing-detail-fr',path:target,sourcePath:p,context:ctx,msgid:src,before:null,after:next,reason:'exact existing bracketed Infantry/Rifleman source label'});
  newContexts.add(ctx);
 }
 additions.set(target,['msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\\n"','',''].join('\r\n')+entries.join('\r\n\r\n')+'\r\n\r\n');
}
if(additions.size!==13||newContexts.size!==159||changes.length!==287)throw Error('Unexpected detail counts '+JSON.stringify({files:additions.size,newContexts:newContexts.size,changes:changes.length}));
const after=scan(pkg);
if(after.size!==327)throw Error('Unexpected V33 package count');
let unchanged=0,modified=0,added=0;
for(const [p,v] of before){
 const w=after.get(p);if(!w)throw Error('Missing output '+p);
 if(p===rel){
  const raw=fs.readFileSync(w.p);if(!raw.equals(Buffer.from(translated,'utf8')))throw Error('V33 legacy FR file differs from exact reconstructed change');
  modified++;
 }else{if(v.sha!==w.sha||v.bytes!==w.bytes)throw Error('Unplanned existing file change '+p);unchanged++}
}
for(const [p,v] of after)if(!before.has(p)){
 const wanted=additions.get(p);if(typeof wanted!=='string')throw Error('Unexpected added file '+p);
 const raw=fs.readFileSync(v.p);if(raw[0]===0xef&&raw[1]===0xbb&&raw[2]===0xbf)throw Error('Unexpected BOM '+p);
 if(decoder.decode(raw)!==wanted||!raw.equals(Buffer.from(wanted,'utf8')))throw Error('New FR file encoding/content mismatch '+p);
 added++;
}
if(unchanged!==313||modified!==1||added!==13||after.get(iface).sha!==before.get(iface).sha)throw Error('Final counts/hash mismatch');
const expected=new Set(changes.map(r=>r.context)),seen=new Map();
for(const [p,v] of after){if(!p.startsWith(frPrefix)||!p.endsWith('.po'))continue;const s=decoder.decode(fs.readFileSync(v.p));for(const m of s.matchAll(/^msgctxt "([^"\r\n]+)"\r?$/gm))if(expected.has(m[1]))seen.set(m[1],(seen.get(m[1])||0)+1)}
if(seen.size!==287||[...seen.values()].some(n=>n!==1))throw Error('FR changed-context collision or missing key');
console.log(JSON.stringify({pass:true,sourceFiles:before.size,candidateFiles:after.size,unchangedExistingFiles:unchanged,modifiedExistingFiles:modified,newFRFiles:added,existingRoleLabelsCorrected:countRole,existingRegimentLabelsCorrected:countRegiment,missingDetailTranslationsAdded:newContexts.size,totalFrenchContextDeltas:changes.length,legacyContextCountUnchanged:count(legacy),legacyUnchangedContexts:count(legacy)-128,changedContextsUnique:true,interfaceArchiveSHA256:after.get(iface).sha,otherLocalesUnchanged:true},null,2));
