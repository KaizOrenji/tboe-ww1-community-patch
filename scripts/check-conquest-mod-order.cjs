'use strict';
// Manual, read-only support tool. No file writes, game launch, save parsing or network.
const fs = require('node:fs');
const BASE = 'mod_3837084006';
const CORE = 'tboe_ww1_community_patch';
const safeId = /^[a-z0-9_.-]+$/i;
const norm = id => id.toLowerCase();
const canonical = id => /^\d+$/.test(id) ? 'mod_'+id : norm(id);
function decode(buffer) {
  if (buffer[0] === 255 && buffer[1] === 254) return buffer.subarray(2).toString('utf16le');
  if (buffer[0] === 254 && buffer[1] === 255) {
    const b = Buffer.from(buffer.subarray(2)); if (b.length % 2) throw Error('Invalid UTF-16BE input');
    return b.swap16().toString('utf16le');
  }
  return buffer.toString('utf8').replace(/^\uFEFF/, '');
}
function tokens(text) {
  const out = [];
  let i = 0;
  while (i < text.length) {
    const ch = text[i];
    if (/\s/.test(ch)) { i++; continue; }
    if (ch === ';' || text.startsWith('//', i)) {
      while (i < text.length && !/[\r\n]/.test(text[i])) i++;
      continue;
    }
    if (ch === '{' || ch === '}') { out.push({type:ch, value:ch}); i++; continue; }
    if (ch === '"') {
      let value = '', closed = false; i++;
      while (i < text.length) {
        const c = text[i++];
        if (c === '"') { closed = true; break; }
        if (c === '\\' && (text[i] === '"' || text[i] === '\\')) value += text[i++];
        else value += c;
      }
      if (!closed) throw Error('Unclosed quoted string');
      out.push({type:'string', value}); continue;
    }
    const start = i;
    while (i < text.length && !/[\s{}";]/.test(text[i]) && !text.startsWith('//', i)) i++;
    if (start === i) throw Error('Unexpected token');
    out.push({type:'word', value:text.slice(start,i)});
  }
  return out;
}
function tree(text) {
  const root = []; const stack = [root];
  for (const token of tokens(text)) {
    if (token.type === '{') { const block = []; stack.at(-1).push(block); stack.push(block); }
    else if (token.type === '}') { if (stack.length === 1) throw Error('Unexpected closing brace'); stack.pop(); }
    else stack.at(-1).push(token);
  }
  if (stack.length !== 1) throw Error('Unclosed brace block');
  return root;
}
function blocks(node, name, result = []) {
  for (const x of node) if (Array.isArray(x)) {
    if (x[0]?.type === 'word' && x[0].value.toLowerCase() === name) result.push(x);
    blocks(x, name, result);
  }
  return result;
}
function parseOptions(text) {
  const found = blocks(tree(text), 'mods');
  if (found.length !== 1) throw Error('Expected exactly one mods block, found ' + found.length);
  const items = found[0].slice(1), ids = [];
  let invalidEntries = 0;
  for (const item of items) {
    if (Array.isArray(item)) { invalidEntries++; continue; }
    const m = item.value.match(/^([a-z0-9_.-]+)(?::([0-9]+))?$/i);
    if (!m) { invalidEntries++; continue; }
    ids.push(norm(m[1]));
  }
  return {ids, invalidEntries};
}
function parseLog(text) {
  const active = []; let events = 0;
  for (const line of text.split(/\r?\n/)) {
    const m = line.match(/(?:^|\]\s+)Mod:\s+(activate|disable)\s+mod\s+([a-z0-9_.-]+)\s*$/i);
    if (!m) continue;
    events++;
    const id = norm(m[2]), at = active.indexOf(id);
    if (at >= 0) active.splice(at, 1);
    if (m[1].toLowerCase() === 'activate') active.push(id);
  }
  return {ids:active, activationEvents:events};
}
function examine(ids, core, expansions, source) {
  const warnings = [], count = new Map(), canonicalOrder = ids.map(canonical), pos = id => canonicalOrder.indexOf(canonical(id));
  for (const id of ids) { const key=canonical(id), list=count.get(key)||[]; list.push(id); count.set(key,list); }
  const duplicateIds = [...count].filter(([,list])=>list.length>1).map(([id,list])=>({id,count:list.length,forms:list}));
  if (duplicateIds.length) warnings.push(source + ': duplicate mod IDs');
  if (pos(BASE)<0) warnings.push(source + ': TBOE base not listed');
  if (pos(core)<0) warnings.push(source + ': selected Community Patch ID not listed');
  if (pos(BASE)>=0 && pos(core)>=0 && pos(BASE)>pos(core)) warnings.push(source + ': Community Patch listed before TBOE base');
  for (const x of expansions) {
    if (pos(x)<0) warnings.push(source + ': requested optional expansion not listed: '+x);
    else if (pos(core)<0 || pos(x)<pos(core)) warnings.push(source + ': optional expansion listed before core: '+x);
  }
  const known = new Set([BASE,core,...expansions].map(canonical));
  return {order:ids,canonicalOrder,duplicateIds,otherMods:ids.filter(x=>!known.has(canonical(x))),warnings};
}
function parseManifest(text) {
  const found = blocks(tree(text),'mod');
  if (found.length!==1) throw Error('Expected one mod manifest block');
  const result={};
  for (const x of found[0]) if(Array.isArray(x) &&
    ['version','mingameversion','maxgameversion'].includes(x[0]?.value?.toLowerCase())) {
    const key=x[0].value.toLowerCase();
    if(x.length!==2 || Array.isArray(x[1]) || result[key]!==undefined) throw Error('Invalid or duplicate manifest version field');
    const value=x[1].value; if(!/^[a-z0-9.+_-]+$/i.test(value)) throw Error('Unexpected manifest version format');
    result[key]=value;
  }
  return result;
}
function cmpVersion(a,b) {
  const parse = v => /^v?\d+(?:\.\d+)*$/i.test(v) ? v.replace(/^v/i,'').split('.').map(Number) : null;
  const aa=parse(a),bb=parse(b); if(!aa||!bb||[...aa,...bb].some(x=>!Number.isSafeInteger(x))) return null;
  for(let i=0;i<Math.max(aa.length,bb.length);i++){let diff=(aa[i]||0)-(bb[i]||0);if(diff)return Math.sign(diff)}
  return 0;
}
function diagnose({options,log,core=CORE,expansions=[],gameVersion,manifests={},peerManifests={}}) {
  core=norm(core); expansions=expansions.map(norm);
  if(![core,...expansions].every(x=>safeId.test(x)) || new Set([BASE,core,...expansions].map(canonical)).size!==2+expansions.length) throw Error('Invalid or repeated requested mod IDs');
  const parsed=parseOptions(options),o=examine(parsed.ids,core,expansions,'options.set'),warnings=[...o.warnings];
  if(parsed.invalidEntries) warnings.push('options.set: unsupported mods block entries: '+parsed.invalidEntries);
  const out={baseId:BASE,patchId:core,expansions,options:o};
  if(log!==undefined){
    const l=parseLog(log);
    if(!l.activationEvents){out.log={activationEvents:0};warnings.push('game.log: no recognized activation events; actual order unknown')}
    else {
      out.log={activationEvents:l.activationEvents,...examine(l.ids,core,expansions,'game.log final observed state')};
      warnings.push(...out.log.warnings);
      if(JSON.stringify(parsed.ids.map(canonical))!==JSON.stringify(l.ids.map(canonical)))warnings.push('game.log final observed active mod order differs from options.set; save/session reload may use different order');
      else if(JSON.stringify(parsed.ids)!==JSON.stringify(l.ids))warnings.push('game.log uses different local/Workshop ID forms for the same canonical order; verify which copy is active');
    }
  }
  out.versions=Object.create(null);
  for(const id of new Set([...Object.keys(manifests),...Object.keys(peerManifests)])){
    const host=manifests[id]!==undefined?parseManifest(manifests[id]):null;
    const peer=peerManifests[id]!==undefined?parseManifest(peerManifests[id]):null;
    out.versions[id]={host,peer};
    if(host&&peer){
      for(const field of ['version','mingameversion','maxgameversion'])if(host[field]&&peer[field]&&host[field]!==peer[field])warnings.push(id+': host/client manifest '+field+' differs');
    }
    for(const [role,m] of [['host',host],['peer',peer]])if(m&&gameVersion){
      for(const [field,sign] of [['mingameversion',-1],['maxgameversion',1]])if(m[field]){
        const v=cmpVersion(gameVersion,m[field]);
        if(v===sign)warnings.push(id+': supplied game version outside '+role+' manifest '+field);
        if(v===null)warnings.push(id+': cannot compare supplied game version to '+role+' '+field);
      }
    }
  }
  out.warnings=warnings;
  out.note='An ordered options list does not prove campaign-save or co-op reload compatibility. Log reflects only recorded final observed activation state. Manifest equality does not prove identical installed content. No profiles or saves changed.';
  return out;
}
function usage(){return 'Usage: node check-conquest-mod-order.cjs --options <options.set> [--log <game.log>] [--patch-id <local-or-workshop-id>] [--expansion <id> ...] [--game-version <version>] [--manifest <id>=<mod.info> ...] [--peer-manifest <id>=<mod.info> ...]'}
function main(argv){
  const cfg={expansions:[],manifests:Object.create(null),peerManifests:Object.create(null)};
  const read=f=>decode(fs.readFileSync(f));
  for(let i=0;i<argv.length;i++){
    const flag=argv[i];if(flag==='--help'){console.log(usage());return 0}
    const value=argv[++i];if(value===undefined)throw Error('Missing argument for '+flag);
    if(flag==='--options')cfg.options=read(value);
    else if(flag==='--log')cfg.log=read(value);
    else if(flag==='--patch-id')cfg.core=value;
    else if(flag==='--expansion')cfg.expansions.push(value);
    else if(flag==='--game-version'){if(!/^v?\d+(?:\.\d+)*$/i.test(value))throw Error('Expected dotted numerical game version');cfg.gameVersion=value}
    else if(flag==='--manifest'||flag==='--peer-manifest'){
      const at=value.indexOf('=');if(at<1)throw Error('Expected id=path');
      const id=canonical(value.slice(0,at)),table=flag==='--manifest'?cfg.manifests:cfg.peerManifests;
      if(!safeId.test(id)||Object.hasOwn(table,id))throw Error('Invalid or duplicate manifest ID');
      table[id]=read(value.slice(at+1));
    }else throw Error('Unknown argument '+flag);
  }
  if(cfg.options===undefined)throw Error('Missing --options');
  const result=diagnose(cfg); console.log(JSON.stringify(result,null,2));
  return result.warnings.length?1:0;
}
module.exports={decode,parseOptions,parseLog,parseManifest,diagnose,cmpVersion};
if(require.main===module){
  // Report only exception category; filesystem exceptions may contain a private path.
  try{process.exitCode=main(process.argv.slice(2))}
  catch(e){console.error('Diagnostic could not finish: '+(e.code?'file read failed ('+e.code+')':e.message));process.exitCode=2}
}


