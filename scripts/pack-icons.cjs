'use strict';
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib');
const lab=process.argv[2]; if(!lab) throw Error("Usage: node pack-icons.cjs SKIRMISH_BUILD_DIRECTORY");
const root=path.join(lab,'icon-patch-v2','resource');
const dst=path.join(lab,'patch','resource','interface.pak');
if(fs.existsSync(dst))throw Error('Destination exists');
const paths=[];
function walk(dir){for(const e of fs.readdirSync(dir,{withFileTypes:true})){let p=path.join(dir,e.name);if(e.isDirectory())walk(p);else paths.push({full:p,name:path.relative(root,p).replace(/\\/g,'/')});}}
walk(path.join(root,'interface'));
const names=new Set(paths.map(p=>p.name));let aliases=0,broken=0,local=[],central=[],offset=0;
for(const p of paths){
 const data=fs.readFileSync(p.full),name=Buffer.from(p.name,'utf8');
 if(p.name.endsWith('.ebm')){aliases++;const dir=path.posix.dirname(p.name);let matches=[...data.toString('utf8').matchAll(/\{frame "([^"]+)"\}/g)];if(matches.length!==4)broken++;for(const m of matches)if(!names.has(dir+'/'+m[1]))broken++}
 const crc=zlib.crc32(data);
 let h=Buffer.alloc(30);h.writeUInt32LE(0x04034b50,0);h.writeUInt16LE(20,4);h.writeUInt16LE(0x800,6);h.writeUInt32LE(crc,14);h.writeUInt32LE(data.length,18);h.writeUInt32LE(data.length,22);h.writeUInt16LE(name.length,26);
 let cd=Buffer.alloc(46);cd.writeUInt32LE(0x02014b50,0);cd.writeUInt16LE(20,4);cd.writeUInt16LE(20,6);cd.writeUInt16LE(0x800,8);cd.writeUInt32LE(crc,16);cd.writeUInt32LE(data.length,20);cd.writeUInt32LE(data.length,24);cd.writeUInt16LE(name.length,28);cd.writeUInt32LE(offset,42);
 local.push(h,name,data);central.push(cd,name);offset+=h.length+name.length+data.length;
}
if(broken)throw Error('Broken icon aliases: '+broken);
const cd=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50,0);end.writeUInt16LE(paths.length,8);end.writeUInt16LE(paths.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);
fs.writeFileSync(dst,Buffer.concat([...local,cd,end]),{flag:'wx'});
console.log(JSON.stringify({entries:paths.length,aliases,broken,root:[...new Set(paths.map(p=>p.name.split('/')[0]))],bytes:fs.statSync(dst).size,dst}));

