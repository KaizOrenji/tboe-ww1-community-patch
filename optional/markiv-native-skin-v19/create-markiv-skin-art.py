from pathlib import Path
import struct,zlib,random,math
root=Path(__file__).resolve().parent
src=(root/'markiv-source'/'mkiv.dds').read_bytes()
assert src[:4]==b'DDS ' and src[84:88]==b'DXT1'
h,w=struct.unpack_from('<II',src,12)
rgb=bytearray(w*h*3)
def unpack(v):return ((v>>11)*255//31,((v>>5)&63)*255//63,(v&31)*255//31)
for y in range((h+3)//4):
 for x in range((w+3)//4):
  c0,c1,mask=struct.unpack_from('<HHI',src,128+(y*((w+3)//4)+x)*8)
  a,b=unpack(c0),unpack(c1)
  c=[a,b,tuple((2*a[i]+b[i])//3 for i in range(3)),tuple((a[i]+2*b[i])//3 for i in range(3))] if c0>c1 else [a,b,tuple((a[i]+b[i])//2 for i in range(3)),(0,0,0)]
  for iy in range(4):
   for ix in range(4):
    xx,yy=x*4+ix,y*4+iy
    if xx<w and yy<h:rgb[(yy*w+xx)*3:(yy*w+xx)*3+3]=bytes(c[(mask>>(2*(iy*4+ix)))&3])
# This is a purely cosmetic game skin. Preserve baked shading/noise; replace the German camouflage colors with subdued khaki.
for i in range(0,len(rgb),3):
 r,g,b=rgb[i:i+3]; l=(r*30+g*59+b*11)/100
 if l<9:continue
 sat=(max(r,g,b)-min(r,g,b))/max(1,max(r,g,b))
 blend=min(.9,.35+sat*.75)
 target=(l*1.13,l*1.02,l*.76)
 for j,c in enumerate((r,g,b)):rgb[i+j]=max(0,min(255,round(c*(1-blend)+target[j]*blend)))
base=bytes(rgb)
# Restore neutral plate artwork over the obsolete captured-vehicle markings.
# Sample nearby painted metal only, not holes, edges or hardware. Cosmetic texture operation.
rng=random.Random(1917)
for x0,y0,x1,y1 in [(128,845,198,920),(542,882,615,965)]:
 samples=[]
 for y in range(y0,y1):
  for x in list(range(x0-10,x0-2))+list(range(x1+2,x1+10)):
   i=(y*w+x)*3;v=base[i:i+3];l=sum(v)/3
   if 25<l<105:samples.append(tuple(v))
 if not samples: raise RuntimeError('No matching painted texture')
 samples.sort(key=lambda c:sum(c))
 middle=samples[len(samples)//5:len(samples)*4//5]
 avg=tuple(sum(c[k] for c in middle)/len(middle) for k in range(3))
 for y in range(y0,y1):
  for x in range(x0,x1):
   edge=min(x-x0,y-y0,x1-1-x,y1-1-y);a=min(1.,edge/7.)
   c=middle[rng.randrange(len(middle))]
   i=(y*w+x)*3
   for k in range(3):rgb[i+k]=max(0,min(255,round((1-a)*base[i+k]+a*(.65*avg[k]+.35*c[k]+rng.uniform(-1.5,1.5)))))
def chunk(tag,b):return struct.pack('>I',len(b))+tag+b+struct.pack('>I',zlib.crc32(tag+b)&0xffffffff)
scan=b''.join(b'\0'+rgb[y*w*3:(y+1)*w*3] for y in range(h))
out=root/'markiv-british.png'
out.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(scan))+chunk(b'IEND',b''))
print('Created original cosmetic variant',out)
