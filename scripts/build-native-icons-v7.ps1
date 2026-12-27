
param(
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$SkirmishResource,
 [Parameter(Mandatory)][string]$InputArchive,
 [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
[IO.Directory]::CreateDirectory($Output)|Out-Null
$destPath=Join-Path $Output 'interface.pak'
if(Test-Path -LiteralPath $destPath){throw 'Use a new output archive'}
$src=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
$base=[IO.Compression.ZipFile]::OpenRead($InputArchive)
$dest=[IO.Compression.ZipFile]::Open($destPath,[IO.Compression.ZipArchiveMode]::Create)
$srcMap=@{};foreach($e in $src.Entries){if($e.Name){$srcMap[$e.FullName]=$e}}
$baseMap=@{};foreach($e in $base.Entries){if($e.Name){$baseMap[$e.FullName]=$e}}
$root='interface/scene/'
$dim=@{unit_icon=@(144,72);unit_icon_small=@(112,48);portrait_squad=@(112,140)}
$rows=@{}
$unitsPath=Join-Path $SkirmishResource 'set\multiplayer\units\ww1_skirmish'
foreach($f in Get-ChildItem $unitsPath -Recurse -Filter 'units_*.set' | Sort-Object FullName){
 $side=$f.BaseName.Substring(6);$raw=[IO.File]::ReadAllText($f.FullName)
 foreach($m in [regex]::Matches($raw,'(?ms)^\{"([^"]+)"\s*\{charge.*?\{content "([^"]+)"\}.*?\{button "([^"]+)"\}.*?^\}')){
  $id=$m.Groups[1].Value;$rows[$id]=[pscustomobject]@{Id=$id;Content=$m.Groups[2].Value;Button=$m.Groups[3].Value;Side=$side}
 }
}
if($rows.Count -lt 100){throw 'Unexpectedly small roster'}
$categories=@{}
foreach($side in 'aus','bel','bul','eng','fra','ger','ita','rus','srb','tur'){
 foreach($group in 'inf1','inf2','empl','vehicles','tanks','doctrine'){
  foreach($id in @(($group+'('+$side+')'),($group+'_menu('+$side+')'))){
   $categories[$id]=$group
  }
  if($group -eq 'empl'){foreach($id in @("emplacement_$side","emplacement($side)","emplacement_menu($side)")){$categories[$id]=$group}}
 }
}
# Parse the original/native exact art and the local V3 alias archive; all sources remain on this computer.
function ReadBytes($e){$s=$e.Open();try{$ms=[IO.MemoryStream]::new();try{$s.CopyTo($ms);return ,$ms.ToArray()}finally{$ms.Dispose()}}finally{$s.Dispose()}}
function ReadText($e){[Text.Encoding]::UTF8.GetString((ReadBytes $e))}
function WriteEntry($name,[byte[]]$data){$e=$dest.CreateEntry($name,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();try{$s.Write($data,0,$data.Length)}finally{$s.Dispose()}}
function IsNative([byte[]]$b,[int]$w,[int]$h){
 return ($b.Length -eq (44+4*$w*$h) -and $b[0] -eq 0 -and $b[1] -eq 0 -and $b[2] -eq 2 -and [BitConverter]::ToUInt16($b,12) -eq $w -and [BitConverter]::ToUInt16($b,14) -eq $h -and $b[16] -eq 32 -and $b[17] -eq 8)
}
# TGA decoding handles the native variant and controlled top/bottom orientation for any valid source TGA.
function DecodeTga([byte[]]$b){
 $w=[BitConverter]::ToUInt16($b,12);$h=[BitConverter]::ToUInt16($b,14);$depth=$b[16]
 if($b[2] -ne 2 -or $b[1] -ne 0 -or $depth -ne 32 -or $w -lt 2 -or $h -lt 2 -or $w -gt 1024 -or $h -gt 1024){return $null}
 $offset=18+[int]$b[0];if($b.Length -lt $offset+$w*$h*4){return $null}
 $img=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $l=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::WriteOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){$srcY=if($b[17] -band 32){$y}else{$h-1-$y};[Runtime.InteropServices.Marshal]::Copy($b,$offset+$srcY*$w*4,[IntPtr]::Add($l.Scan0,$y*$l.Stride),$w*4)}}finally{$img.UnlockBits($l)}
 return $img
}
function BitmapFrom($e){
 $bytes=ReadBytes $e
 if($e.Name.EndsWith('.tga',[StringComparison]::OrdinalIgnoreCase)){return (DecodeTga $bytes)}
 if(!$e.Name.EndsWith('.png',[StringComparison]::OrdinalIgnoreCase)){return $null}
 $ms=[IO.MemoryStream]::new($bytes);try{$im=[Drawing.Image]::FromStream($ms,$true,$true);try{return [Drawing.Bitmap]::new($im)}finally{$im.Dispose()}}catch{return $null}finally{$ms.Dispose()}
}
$sourceCache=@{};$badSources=[Collections.Generic.List[string]]::new()
function ValidImage($e,[string]$origin){
 if(!$e){return $false};$key="$origin|$($e.FullName)"
 if($sourceCache.ContainsKey($key)){return $sourceCache[$key]}
 try{$bmp=BitmapFrom $e;if(!$bmp){$ok=$false}else{$ok=$bmp.Width -gt 1 -and $bmp.Height -gt 1;$bmp.Dispose()}}catch{$ok=$false}
 $sourceCache[$key]=$ok;if(!$ok){$badSources.Add($key)};return $ok
}
function FindDirect([string]$id,[string]$d,[int]$state){
 foreach($ext in 'tga','png'){ $key="$root$d/$($id)_$($state.ToString('00')).$ext";$e=$srcMap[$key];if(ValidImage $e 'source'){return [pscustomobject]@{Entry=$e;Origin='source';Exact=$true}}}
 return $null
}
function FindAlias([string]$id,[string]$d,[int]$state){
 $alias=$baseMap["$root$d/$id.ebm"];if(!$alias){return $null}
 $m=[regex]::Matches((ReadText $alias),'\{frame "([^"]+)"\}')
 if($m.Count -le $state){return $null};$e=$baseMap["$root$d/"+$m[$state].Groups[1].Value]
 if(ValidImage $e 'base'){return [pscustomobject]@{Entry=$e;Origin='base';Exact=$true}}
 return $null
}
function FindCard($row,[string]$d,[int]$state){
 $id=$row.Id
 $s=FindDirect $id $d $state;if($s){return $s}
 $s=FindAlias $id $d $state;if($s){return $s}
 # Where the upstream card was published only in a misnamed directory or another size, reuse actual exact artwork.
 foreach($alt in @('unit_icon','unit_icon_small','unit_iconn','portrait_squad')|Where {$_ -ne $d}){
  $s=FindDirect $id $alt $state;if($s){return $s}
  if($alt -ne 'unit_iconn'){$s=FindAlias $id $alt $state;if($s){return $s}}
 }
 # A single original file or one available state still gives the correct image.
 foreach($alt in @($d,'unit_icon','unit_icon_small','unit_iconn','portrait_squad')|Select-Object -Unique){
  $s=FindDirect $id $alt 0;if($s){$s.Exact=$false;return $s}
  $s=FindAlias $id $alt 0;if($s){$s.Exact=$false;return $s}
 }
 # Use existing real WW1 V3 cards for related roster; avoid wrong faction or invented asset.
 $stem=$id -replace '\([a-z]+\)$',''
 foreach($alt in @($d,'unit_icon','unit_icon_small','unit_iconn','portrait_squad')|Select-Object -Unique){
  foreach($n in @($stem,($stem -replace ('_'+$row.Side+'$'),''))|Select-Object -Unique){$s=FindDirect $n $alt 0;if($s){$s.Exact=$false;return $s}}
 }
 $breed=@([regex]::Matches($row.Content,'mp/[^:\s\)\("]+')|ForEach-Object {$_.Value}|Select-Object -First 1)
 if($breed.Count -and $breed[0] -match '^mp/[^/]+/191([4-8])/([^/]+)$'){
  foreach($yy in @('1'+$Matches[1],'16','18','15','14','17')|Select-Object -Unique){
   $key="$root"+"portrait/$($yy)_$($Matches[2]).png";$e=$srcMap[$key];if(ValidImage $e 'source'){return [pscustomobject]@{Entry=$e;Origin='source';Exact=$false}}
  }
 }
 return $null
}
function NativeBytes([Drawing.Bitmap]$img){
 $w=$img.Width;$h=$img.Height;$b=[byte[]]::new(44+4*$w*$h);$b[2]=2;[Array]::Copy([BitConverter]::GetBytes([uint16]$w),0,$b,12,2);[Array]::Copy([BitConverter]::GetBytes([uint16]$h),0,$b,14,2);$b[16]=32;$b[17]=8
 $lock=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($lock.Scan0,$y*$lock.Stride),$b,18+($h-1-$y)*$w*4,$w*4)}}finally{$img.UnlockBits($lock)}
 $footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);return ,$b
}
$frameCache=@{}
$stats=@{sourceDirect=0;sourceConverted=0;baseConverted=0;category=0;fallback=0;generic=0;preservedPortrait=0;newPortrait=0}
$labels=@{inf1='INF';inf2='SUP';empl='ART';vehicles='VEH';tanks='TANK';doctrine='DOC'}
# Localized text is impossible for a faction-only texture key. Distinct simple pictograms + international tags avoid relying on colour.
function DrawCategory([string]$d,[string]$group,[int]$state){
 $w=$dim[$d][0];$h=$dim[$d][1];$key="category|$d|$group|$state";if($frameCache.ContainsKey($key)){return ,$frameCache[$key]}
 $bmp=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp)
 try{
  $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias;$g.Clear([Drawing.Color]::FromArgb(34,34,32))
  $fg=[Drawing.Color]::FromArgb(240,239,228);$brush=[Drawing.SolidBrush]::new($fg);$pen=[Drawing.Pen]::new($fg,2.4)
  $frame=[Drawing.Pen]::new([Drawing.Color]::FromArgb(158,153,140),1);$g.DrawRectangle($frame,0,0,$w-1,$h-1);$frame.Dispose()
  # Mark hover and pressed states with shape/brightness, not colour alone.
  if($state -eq 1){$g.DrawRectangle($pen,2,2,$w-5,$h-5)}
  if($state -eq 2){$line=[Drawing.Pen]::new($fg,3);$g.DrawLine($line,4,$h-4,$w-4,$h-4);$line.Dispose()}
  if($state -eq 3){$brush.Dispose();$pen.Dispose();$fg=[Drawing.Color]::FromArgb(166,165,155);$brush=[Drawing.SolidBrush]::new($fg);$pen=[Drawing.Pen]::new($fg,2.4)}
  $scale=[single]($h/48.0);$g.TranslateTransform(3,0);$g.ScaleTransform($scale,$scale)
  switch($group){
   'inf1' { foreach($x in @(8,20,32)){ $g.FillEllipse($brush,$x,8,7,7);$g.FillRectangle($brush,$x,17,7,16);$g.DrawLine($pen,$x+2,32,$x+2,39);$g.DrawLine($pen,$x+5,32,$x+5,39)}}
   'inf2' { $g.FillRectangle($brush,10,19,24,7);$g.FillRectangle($brush,18,11,8,23);$g.DrawRectangle($pen,6,6,32,32) }
   'empl' { $g.DrawEllipse($pen,7,11,29,25);$g.DrawLine($pen,7,23,36,23);$g.DrawLine($pen,21,11,21,36);$g.DrawEllipse($pen,17,19,8,8) }
   'vehicles' { $g.DrawRectangle($pen,6,13,22,17);$g.DrawRectangle($pen,28,18,13,12);$g.FillEllipse($brush,11,27,9,9);$g.FillEllipse($brush,30,27,9,9) }
   'tanks' { $g.DrawRectangle($pen,6,22,36,14);$g.FillRectangle($brush,11,16,23,8);$g.FillRectangle($brush,20,12,14,7);$g.DrawLine($pen,34,15,43,15);foreach($x in 11,20,29){$g.DrawEllipse($pen,$x,25,7,7)} }
   'doctrine' { $g.DrawRectangle($pen,8,7,30,32);foreach($y in 14,22,30){$g.DrawLine($pen,13,$y,33,$y);$g.FillEllipse($brush,10,$y-1,2,2)} }
  }
  $g.ResetTransform()
  $text=$labels[$group];$font=[Drawing.Font]::new('Arial Narrow',([single]($h*0.36)),[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
  $fmt=[Drawing.StringFormat]::new();$fmt.Alignment=[Drawing.StringAlignment]::Center;$fmt.LineAlignment=[Drawing.StringAlignment]::Center;$fmt.FormatFlags=[Drawing.StringFormatFlags]::NoWrap
  $left=[single]($h*.96);if($left -lt $w-10){$available=$w-$left-5;while($g.MeasureString($text,$font).Width -gt $available -and $font.Size -gt 10){$size=$font.Size-1;$font.Dispose();$font=[Drawing.Font]::new('Arial Narrow',[single]$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)};$g.DrawString($text,$font,$brush,[Drawing.RectangleF]::new($left,0,$w-$left-2,$h),$fmt)}else{$g.DrawString($text,$font,$brush,[Drawing.RectangleF]::new(0,$h*.65,$w,$h*.35),$fmt)}
  $font.Dispose();$fmt.Dispose();$brush.Dispose();$pen.Dispose()
 }finally{$g.Dispose()}
 try{$bytes=NativeBytes $bmp}finally{$bmp.Dispose()};$frameCache[$key]=$bytes;return ,$bytes
}
function CardBytes($row,[string]$d,[int]$state){
 $w=$dim[$d][0];$h=$dim[$d][1];$s=FindCard $row $d $state
 if(!$s){$stats.generic++;return ,(DrawCategory $d $row.Button $state)}
 if(!$s.Exact){$stats.fallback++}
 $key="$($s.Origin)|$($s.Entry.FullName)|$d|$state|$($s.Exact)"
 # preserve native exact source data, without recompressing pixels.
 if($s.Origin -eq 'source' -and $s.Entry.Name.EndsWith('.tga') -and $s.Exact){$b=ReadBytes $s.Entry;if(IsNative $b $w $h){$stats.sourceDirect++;return ,$b}}
 if($s.Origin -eq 'source'){$stats.sourceConverted++}else{$stats.baseConverted++}
 if($frameCache.ContainsKey($key)){return ,$frameCache[$key]}
 $im=BitmapFrom $s.Entry;if(!$im){throw "Image decode changed: $($s.Entry.FullName)"}
 $bmp=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp)
 try{
  $g.Clear([Drawing.Color]::FromArgb(28,27,25));$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $scale=[Math]::Min([double]$w/$im.Width,[double]$h/$im.Height);$dw=[int]($scale*$im.Width);$dh=[int]($scale*$im.Height)
  $g.DrawImage($im,[Drawing.Rectangle]::new([int](($w-$dw)/2),[int](($h-$dh)/2),$dw,$dh))
  if(!$s.Exact -and $state -gt 0){$a=@(0,24,48,100)[$state];$tint=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb($a,0,0,0));$g.FillRectangle($tint,0,0,$w,$h);$tint.Dispose()}
 }finally{$g.Dispose();$im.Dispose()}
 try{$b=NativeBytes $bmp}finally{$bmp.Dispose()};$frameCache[$key]=$b;return ,$b
}
$portraitNeeded=@{}
foreach($id in $rows.Keys){
 $ok=$true
 foreach($i in 0..3){$e=$baseMap["$root"+"portrait_squad/$($id)_$($i.ToString('00')).tga"];if(!$e -or $e.Length -ne 62764){$ok=$false;break}}
 if(!$ok){$portraitNeeded[$id]=$true}else{$stats.preservedPortrait++}
}
function WriteCard([string]$id,[string]$d,$row,[string]$category){
 $prefix="$root$d/";$lines=@('{bitmap')
 foreach($i in 0..3){
  $name="$($id)_$($i.ToString('00')).tga";$b=if($category){$stats.category++;DrawCategory $d $category $i}else{CardBytes $row $d $i}
  if(!(IsNative $b $dim[$d][0] $dim[$d][1])){throw "Output frame failed native header check $name"}
  WriteEntry ($prefix+$name) $b;$lines+=(' {frame "'+$name+'"}')
 }
 $lines+='}';WriteEntry ($prefix+$id+'.ebm') ([Text.Encoding]::UTF8.GetBytes(($lines -join [Environment]::NewLine)))
}
try{
 foreach($e in $base.Entries){
  if(!$e.Name){continue}
  $dir=($e.FullName -split '/')[2]
  # Every previous local unit-icon alias/PNG is regenerated in native form. Keep unrelated original or Conquest portraits.
  if($dir -in @('unit_icon','unit_icon_small')){continue}
  if($dir -eq 'portrait_squad'){
   $stem=$e.Name -replace '_(0[0-3])\.(png|tga|dds)$','' -replace '\.ebm$',''
   if($portraitNeeded.ContainsKey($stem)){continue}
  }
  $o=$dest.CreateEntry($e.FullName,[IO.Compression.CompressionLevel]::Fastest);$a=$e.Open();$b=$o.Open();try{$a.CopyTo($b)}finally{$a.Dispose();$b.Dispose()}
 }
 foreach($id in ($categories.Keys|Sort-Object)){foreach($d in @('unit_icon','unit_icon_small')){WriteCard $id $d $null $categories[$id]}}
 $count=0
 foreach($row in ($rows.Values|Sort-Object Id)){
  foreach($d in @('unit_icon','unit_icon_small')){WriteCard $row.Id $d $row ''}
  if($portraitNeeded.ContainsKey($row.Id)){WriteCard $row.Id 'portrait_squad' $row '';$stats.newPortrait++}
  $count++;if($count%250 -eq 0){"$count/$($rows.Count)"}
 }
}finally{$dest.Dispose();$src.Dispose();$base.Dispose()}
# Validate packed output references and full native frame headers for every active ID and category.
$z=[IO.Compression.ZipFile]::OpenRead($destPath);$validated=0;$previewIds=@('squad_officer_1_con_15_bel(bel)','squad_officer_1_con_16_bel(bel)','inf1(fra)','inf2(fra)','empl(fra)','vehicles_menu(fra)','tanks_menu(fra)','doctrine(fra)')
try{
 foreach($id in @($rows.Keys)+@($categories.Keys)){
  $dirs=if($categories.ContainsKey($id)){@('unit_icon','unit_icon_small')}else{@('unit_icon','unit_icon_small','portrait_squad')}
  foreach($d in $dirs){
   $prefix="$root$d/";$alias=$z.GetEntry($prefix+$id+'.ebm');if(!$alias){throw "Missing EBM $prefix$id"}
   $matches=[regex]::Matches((ReadText $alias),'\{frame "([^"]+)"\}');if($matches.Count -ne 4){throw "Wrong frame count $id"}
   foreach($m in $matches){$e=$z.GetEntry($prefix+$m.Groups[1].Value);if(!$e){throw "Missing frame $id"};$b=ReadBytes $e
    if(!(IsNative $b $dim[$d][0] $dim[$d][1])){throw "Invalid packed native frame $($e.FullName)"};$validated++
   }
   if($d -eq 'unit_icon' -and $id -in $previewIds){$e=$z.GetEntry($prefix+$id+'_00.tga');$bmp=DecodeTga (ReadBytes $e);try{$bmp.Save((Join-Path $Output ($id+'.png')),[Drawing.Imaging.ImageFormat]::Png)}finally{$bmp.Dispose()}}
  }
 }
}finally{$z.Dispose()}
[pscustomobject]@{UnitIds=$rows.Count;CategoryIds=$categories.Count;NativeFramesValidated=$validated;Stats=$stats;InvalidSourceImages=$badSources.Count;ArchiveBytes=(Get-Item $destPath).Length}|ConvertTo-Json -Depth 4|Set-Content (Join-Path $Output 'validation.json')
$badSources|Set-Content (Join-Path $Output 'invalid-source-images.txt')
Get-Content (Join-Path $Output 'validation.json')
