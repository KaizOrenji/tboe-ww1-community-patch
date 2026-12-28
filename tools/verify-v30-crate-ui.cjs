'use strict'; const fs=require('node:fs'),crypto=require('node:crypto'),zlib=require('node:zlib');
function sha(b){return crypto.createHash('sha256').update(b).digest('hex')}
function shaFile(p){
 const h=crypto.createHash('sha256'),fd=fs.openSync(p,'r'),buf=Buffer.alloc(1024*1024);
 try{for(;;){const n=fs.readSync(fd,buf,0,buf.length,null);if(!n)break;h.update(buf.subarray(0,n))}}finally{fs.closeSync(fd)}
 return h.digest('hex')
}
function readAll(fd,position,n){
 if(n<0||n>0x7fffffff)throw Error('Bad read size '+n);
 const b=Buffer.alloc(n);let off=0;
 while(off<n){let cnt=fs.readSync(fd,b,off,n-off,position+off);if(!cnt)throw Error('short read at '+(position+off));off+=cnt}
 return b
}
function openZip(file,label){
 const fd=fs.openSync(file,'r'),size=fs.fstatSync(fd).size;
 try{
  const tail=readAll(fd,Math.max(0,size-65557),Math.min(65557,size));
  let i=tail.lastIndexOf(Buffer.from([0x50,0x4b,5,6]));
  if(i<0||i+22>tail.length)throw Error('No EOCD '+label);
  const e=tail.subarray(i),count=e.readUInt16LE(10),centralSize=e.readUInt32LE(12),centralOffset=e.readUInt32LE(16),commentLen=e.readUInt16LE(20);
  if(e.readUInt16LE(4)!==0||e.readUInt16LE(6)!==0||e.readUInt16LE(8)!==count)throw Error('Spanned ZIP unsupported');
  if(count===65535||centralSize===0xffffffff||centralOffset===0xffffffff)throw Error('Unexpected ZIP64; refuse unsafe raw merge');
  if(i+22+commentLen!==tail.length)throw Error('EOCD comment/trailing bytes mismatch');
  if(centralOffset+centralSize!==size-tail.length+i)throw Error('Central directory gap; unsupported');
  const cd=readAll(fd,centralOffset,centralSize),entries=[],names=new Set(),folded=new Set();
  let j=0;
  for(let n=0;n<count;n++){
   if(j+46>cd.length||cd.readUInt32LE(j)!==0x02014b50)throw Error('Bad CEN '+label);
   const nameLen=cd.readUInt16LE(j+28),extraLen=cd.readUInt16LE(j+30),cmtLen=cd.readUInt16LE(j+32),len=46+nameLen+extraLen+cmtLen;
   if(j+len>cd.length)throw Error('Truncated central entry');
   const central=Buffer.from(cd.subarray(j,j+len)),rawName=central.subarray(46,46+nameLen),name=rawName.toString('utf8');
   if(!name||name.includes('\uFFFD')||name.includes('\\')||name.startsWith('/')||name.split('/').includes('..'))throw Error('Unexpected archive path '+name);
   if(names.has(name)||folded.has(name.toLowerCase()))throw Error('Duplicate archive path '+name);
   names.add(name);folded.add(name.toLowerCase());
   const offset=central.readUInt32LE(42),crc=central.readUInt32LE(16),packed=central.readUInt32LE(20),unpacked=central.readUInt32LE(24),method=central.readUInt16LE(10),flags=central.readUInt16LE(8);
   if(offset===0xffffffff||packed===0xffffffff||unpacked===0xffffffff)throw Error('ZIP64 entry '+name);
   if((flags&1)!==0||![0,8].includes(method))throw Error('Unsupported compression/encryption '+name);
   const header=readAll(fd,offset,30);
   if(header.readUInt32LE(0)!==0x04034b50)throw Error('Missing local header '+name);
   const localNameLen=header.readUInt16LE(26),localExtraLen=header.readUInt16LE(28);
   const localName=readAll(fd,offset+30,localNameLen);
   if(!localName.equals(rawName))throw Error('Local/CEN name mismatch '+name);
   const payloadOffset=offset+30+localNameLen+localExtraLen;
   if(payloadOffset+packed>centralOffset)throw Error('Payload beyond local area '+name);
   entries.push({name,central,offset,payloadOffset,packed,unpacked,method,flags,crc,label,fd});
   j+=len;
  }
  if(j!==cd.length)throw Error('Unparsed central directory bytes '+label);
  const order=[...entries].sort((a,b)=>a.offset-b.offset);
  for(let n=0;n<order.length;n++){const x=order[n],end=n+1<order.length?order[n+1].offset:centralOffset;if(end<x.payloadOffset+x.packed)throw Error('Overlapping local records '+x.name);x.recordSize=end-x.offset}
  return {fd,entries,comment:Buffer.from(e.subarray(22,22+commentLen)),label};
 }catch(err){fs.closeSync(fd);throw err}
}
function hashes(entry,raw){
 const payload=raw.subarray(entry.payloadOffset-entry.offset,entry.payloadOffset-entry.offset+entry.packed);
 const data=entry.method===0?payload:zlib.inflateRawSync(payload);
 if(data.length!==entry.unpacked)throw Error('Inflated length mismatch '+entry.name);
 const crc=zlib.crc32(data)>>>0;
 if(crc!==entry.crc)throw Error('CRC mismatch '+entry.name);
 return {sha256:sha(data),rawRecordSha256:sha(raw),compressedSha256:sha(payload),crc32:crc.toString(16).padStart(8,'0'),unpacked:entry.unpacked,packed:entry.packed};
}
const cardIds=["inf_crate_bul","squad_inf_crate_bel_con_14(bel)","squad_inf_crate_bel_con_15(bel)","squad_inf_crate_bel_con_16(bel)","squad_inf_crate_bel_con_18(bel)","squad_inf_crate_eng_con_14(eng)","squad_inf_crate_eng_con_14(fra)","squad_inf_crate_eng_con_15(eng)","squad_inf_crate_eng_con_15(fra)","squad_inf_crate_eng_con_15(ita)","squad_inf_crate_eng_con_15(tur)","squad_inf_crate_eng_con_16(eng)","squad_inf_crate_eng_con_16(fra)","squad_inf_crate_eng_con_16(ita)","squad_inf_crate_eng_con_18(eng)","squad_inf_crate_eng_con_18(fra)","squad_inf_crate_eng_con_18(ita)","squad_inf_crate_mne_con_15(mne)","squad_inf_crate_srb_con_15(srb)","squad_inf_crate_srb_con_16(srb)","squad_inf_crate_srb_con_18(srb)"];
const basePath=process.argv[2], candidatePath=process.argv[3];
if(!basePath||!candidatePath) throw Error('Usage: node verify-v30-crate-ui.cjs ORIGINAL_V27_INTERFACE_PAK CANDIDATE_V30_INTERFACE_PAK');
const baseSHA='5f1274715ddd170c65dbf8d5e919155e522ed23d6e2a6026f900979ef38587ef';
const finalSHA='20286bcf8d7e85fb543c5e77109b1d80da67989aadb8630c7cc94d5ee8571fcf';
const expected=new Set(cardIds.flatMap(id=>['portrait_squad','unit_icon','unit_icon_small'].flatMap(fmt=>[0,1,2,3].map(state=>'interface/scene/'+fmt+'/'+id+'_0'+state+'.tga'))));
if(expected.size!==252)throw Error('Expected 252 unique target paths');
if(shaFile(basePath)!==baseSHA)throw Error('V27 archive SHA mismatch');
if(shaFile(candidatePath)!==finalSHA)throw Error('V30 archive SHA mismatch');
const a=openZip(basePath,'V27'),b=openZip(candidatePath,'V30');
try{
 if(a.entries.length!==49988||b.entries.length!==49988)throw Error('Unexpected archive entry counts');
 const bm=new Map(b.entries.map(r=>[r.name,r]));
 let changed=0,unchanged=0;
 for(const x of a.entries){
   const y=bm.get(x.name);if(!y)throw Error('Missing output entry '+x.name);
   const p=hashes(x,readAll(a.fd,x.offset,x.recordSize)),q=hashes(y,readAll(b.fd,y.offset,y.recordSize));
   const keys=['sha256','rawRecordSha256','compressedSha256','crc32','unpacked','packed'];
   if(expected.has(x.name)){
     if(p.sha256===q.sha256)throw Error('Target was not replaced '+x.name);
     // Confirm dimensions, encoding, border pixels and full alpha channel using decoded TGA data.
     const unz=(e)=>{const bytes=readAll(e.fd,e.payloadOffset,e.packed);return e.method===0?bytes:zlib.inflateRawSync(bytes)};
     const old=unz(x),cur=unz(y),fmt=x.name.split('/')[2],dims={portrait_squad:[112,140],unit_icon:[144,72],unit_icon_small:[112,48]}[fmt];
     if(!dims)throw Error('Invalid format '+x.name);
     const [w,h]=dims;
     for(const image of [old,cur])if(image[2]!==2||image[16]!==32||image[17]!==8||image.readUInt16LE(12)!==w||image.readUInt16LE(14)!==h||image.length!==44+4*w*h)throw Error('TGA encoding/dimensions mismatch '+x.name);
     if(!old.subarray(0,18).equals(cur.subarray(0,18))||!old.subarray(-26).equals(cur.subarray(-26)))throw Error('Header or footer differs '+x.name);
     for(let row=0;row<h;row++)for(let col=0;col<w;col++){const off=18+(row*w+col)*4;if(old[off+3]!==cur[off+3])throw Error('Alpha differs '+x.name);if(row===0||row===h-1||col===0||col===w-1)if(!old.subarray(off,off+4).equals(cur.subarray(off,off+4)))throw Error('Border differs '+x.name)}
     changed++;
   }else{
     for(const k of keys)if(p[k]!==q[k])throw Error('Unexpected change '+x.name+' '+k);
     unchanged++;
   }
 }
 if(changed!==252||unchanged!==49736)throw Error('Final count mismatch');
 console.log(JSON.stringify({pass:true,sourceArchiveSHA256:baseSHA,candidateArchiveSHA256:finalSHA,entries:a.entries.length,changed,unchanged,cardIds:cardIds.length,bordersAndAlphaPreserved:true},null,2));
}finally{fs.closeSync(a.fd);fs.closeSync(b.fd)}

