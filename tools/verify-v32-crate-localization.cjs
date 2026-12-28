'use strict'; const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const labels={"fr":"Caisse de ravitaillement russe","de":"Russische Versorgungskiste","es":"Caja de suministros rusa","it":"Cassa di rifornimenti russa","pl":"Rosyjska skrzynia zaopatrzeniowa","ru":"Ящик снабжения русской армии","ua":"Ящик постачання російської армії","tr":"Rus ikmal sandığı","ch":"俄军补给箱"};
const base=process.argv[2],candidate=process.argv[3];
if(!base||!candidate)throw Error('Usage: node verify-v32-crate-localization.cjs V31_PACKAGE V32_PACKAGE');
const ctx='desc/entity/inf_crate_rus',newMsg='Russian Supply Crate';
const def='localizations/default/interface/text/desc/set_vehicles_armored_car.pot';
const iface='resource/interface.pak',ifaceHash='9a61429dc95afe8417be00b17e8cb66ae6925bcd23155244c652ab483777cd6b';
function hashFile(p){const h=crypto.createHash('sha256'),fd=fs.openSync(p,'r'),buf=Buffer.alloc(1024*1024);try{for(;;){let n=fs.readSync(fd,buf,0,buf.length,null);if(!n)break;h.update(buf.subarray(0,n))}}finally{fs.closeSync(fd)}return h.digest('hex')}
function enumerate(root,dir=root,out=new Map()){for(const e of fs.readdirSync(dir,{withFileTypes:true})){const p=path.join(dir,e.name);if(e.isSymbolicLink())throw Error('Unexpected symlink '+e.name);if(e.isDirectory())enumerate(root,p,out);else if(e.isFile()){const rel=path.relative(root,p).replace(/\\/g,'/');if(out.has(rel))throw Error('Duplicate file '+rel);out.set(rel,{p,sha:hashFile(p)})}}return out}
const a=enumerate(base),b=enumerate(candidate);if(a.size!==305||b.size!==314)throw Error('Unexpected file counts');
if(a.get(iface).sha!==ifaceHash||b.get(iface).sha!==ifaceHash)throw Error('Visual archive not identical');
const additions=new Set(Object.keys(labels).map(l=>'localizations/'+l+'/interface/text/desc/set_vehicles_armored_car.po'));
for(const [p,v] of a){const w=b.get(p);if(!w)throw Error('Missing output '+p);if(p!==def&&v.sha!==w.sha)throw Error('Unexpected file change '+p)}
for(const p of b.keys())if(!a.has(p)&&!additions.has(p))throw Error('Unexpected added file '+p);
const old=fs.readFileSync(a.get(def).p).toString('latin1'),cur=fs.readFileSync(b.get(def).p).toString('latin1');
const anchor='msgctxt "'+ctx+'"\nmsgid "Russian Ammo Crate"\nmsgstr ""',repl=anchor.replace('Russian Ammo Crate',newMsg);
if(old.split(anchor).length!==2||cur!==old.replace(anchor,repl))throw Error('Default POT changed beyond single source message');
const decoder=new TextDecoder('utf-8',{fatal:true});
const found=[];
for(const [l,txt] of Object.entries(labels)){
 const rel='localizations/'+l+'/interface/text/desc/set_vehicles_armored_car.po';
 if(a.has(rel)||!b.has(rel))throw Error('Locale addition collision/missing '+l);
 const bytes=fs.readFileSync(b.get(rel).p);
 if(bytes[0]===0xef&&bytes[1]===0xbb&&bytes[2]===0xbf)throw Error('Unexpected BOM '+l);
 const expected=['msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\\n"','','msgctxt "'+ctx+'"','msgid "'+newMsg+'"','msgstr "'+txt+'"','',''].join('\r\n');
 if(decoder.decode(bytes)!==expected)throw Error('Locale content/encoding mismatch '+l);
 let count=0;const prefix='localizations/'+l+'/interface/text/desc/';
 for(const [p,v] of b){if(!p.startsWith(prefix)||!p.endsWith('.po'))continue;const s=decoder.decode(fs.readFileSync(v.p));count+=(s.match(/^msgctxt "desc\/entity\/inf_crate_rus"\r?$/gm)||[]).length}
 if(count!==1)throw Error('Context collision in locale '+l);
 found.push(l)
}
if(found.length!==9)throw Error('Missing language');
console.log(JSON.stringify({pass:true,sourceFiles:a.size,candidateFiles:b.size,unchangedExistingFiles:304,changedExistingFiles:1,newLocaleFiles:9,distinctContextsChanged:1,locales:['default',...found],interfaceArchiveSHA256:ifaceHash},null,2));
