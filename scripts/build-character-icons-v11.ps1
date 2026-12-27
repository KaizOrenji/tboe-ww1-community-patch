
param(
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$InputArchive,
 [Parameter(Mandatory)][string]$Manifest,
 [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
[IO.Directory]::CreateDirectory($Output)|Out-Null
$outPath=Join-Path $Output 'interface.pak';if(Test-Path -LiteralPath $outPath){throw 'Use a new archive output'}
$source=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
$old=[IO.Compression.ZipFile]::OpenRead($InputArchive)
$zip=[IO.Compression.ZipFile]::Open($outPath,[IO.Compression.ZipArchiveMode]::Create)
$prefix='interface/scene/'
# Manifest must contain exact generated game unit ID and the existing fictional character breed path list.
$rows=@(Import-Csv $Manifest|Sort-Object Id -Unique)
if(!$rows.Count){throw 'Empty character manifest'}
$dims=@{unit_icon=@(144,72);unit_icon_small=@(112,48);portrait_squad=@(112,140)}
$report=[Collections.Generic.List[object]]::new()
function ReadBytes($e){$s=$e.Open();try{$m=[IO.MemoryStream]::new();try{$s.CopyTo($m);return ,$m.ToArray()}finally{$m.Dispose()}}finally{$s.Dispose()}}
function ReadText($e){[Text.Encoding]::UTF8.GetString((ReadBytes $e))}
function EncodeTga([Drawing.Bitmap]$img){
 $w=$img.Width;$h=$img.Height;$b=[byte[]]::new(44+4*$w*$h);$b[2]=2;[Array]::Copy([BitConverter]::GetBytes([uint16]$w),0,$b,12,2);[Array]::Copy([BitConverter]::GetBytes([uint16]$h),0,$b,14,2);$b[16]=32;$b[17]=8
 $lock=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($lock.Scan0,$y*$lock.Stride),$b,18+($h-1-$y)*$w*4,$w*4)}}finally{$img.UnlockBits($lock)}
 $footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);return ,$b
}
function DecodeTga([byte[]]$b){
 $w=[BitConverter]::ToUInt16($b,12);$h=[BitConverter]::ToUInt16($b,14)
 if($b[2] -ne 2 -or $b[16] -ne 32 -or $b[17] -ne 8 -or $b.Length -ne 44+4*$w*$h){throw 'Invalid native TGA'}
 $img=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$l=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::WriteOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){[Runtime.InteropServices.Marshal]::Copy($b,18+($h-1-$y)*$w*4,[IntPtr]::Add($l.Scan0,$y*$l.Stride),$w*4)}}finally{$img.UnlockBits($l)}
 return $img
}
function WriteEntry($name,[byte[]]$b){if($old.GetEntry($name)){throw "Existing archive entry would be overwritten: $name"};$e=$zip.CreateEntry($name,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();try{$s.Write($b,0,$b.Length)}finally{$s.Dispose()}}
$bitmaps=@{}
function ResolvePortrait([string]$breed){
 $e=$set.GetEntry("set/breed/$breed.set");if(!$e){throw "Missing exact character breed definition $breed"}
 $tag=[regex]::Match((ReadText $e),'\{portrait\s+"([^"]+)"\}').Groups[1].Value
 if(!$tag){throw "No portrait field in exact breed $breed"}
 $path="$prefix"+"portrait/$tag.png"
 $e=$source.GetEntry($path)
 if(!$e){throw "Missing exact specified local portrait: $breed -> $path"}
 if(!$bitmaps.ContainsKey($path)){
  $ms=[IO.MemoryStream]::new((ReadBytes $e));try{$im=[Drawing.Image]::FromStream($ms,$true,$true);try{$bitmaps[$path]=[Drawing.Bitmap]::new($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}
 }
 return $path
}
$cards=@{}
foreach($r in $rows){
 $refs=@([regex]::Matches($r.Content,'mp/[^:\s\)\("]+')|ForEach-Object {$_.Value}|Select-Object -Unique)
 if(!$refs.Count){throw "No exact character reference in $($r.Id)"}
 $keys=@(@(foreach($b in $refs){ResolvePortrait $b})|Select-Object -Unique)
 if(!$keys.Count){throw "No exact character art for $($r.Id)"}
 $cards[$r.Id]=@($keys|Select-Object -First 3)
 $report.Add([pscustomobject]@{Id=$r.Id;Faction=$r.Side;Year=$r.Year;PortraitSources=($keys -join ';');ShownPortraits=$cards[$r.Id].Count})
}
function BuildCard($r,$d,$state){
 $w=$dims[$d][0];$h=$dims[$d][1]
 $imgs=@(foreach($k in $cards[$r.Id]){$bitmaps[$k]})
 if($d -eq 'portrait_squad'){$imgs=@($imgs[0])}
 $img=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($img)
 try{
  $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::HighQuality;$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$g.Clear([Drawing.Color]::FromArgb(26,24,21))
  $bg=[Drawing.Drawing2D.LinearGradientBrush]::new([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Color]::FromArgb(56,52,45),[Drawing.Color]::FromArgb(18,17,15),[Drawing.Drawing2D.LinearGradientMode]::Vertical);$g.FillRectangle($bg,0,0,$w,$h);$bg.Dispose()
  $n=$imgs.Count;$cell=[double]($w-4)/$n
  for($j=0;$j -lt $n;$j++){
   $src=$imgs[$j]
   $scale=[Math]::Min(($cell+4)/$src.Width,($h-4)/$src.Height);$dw=[int]($scale*$src.Width);$dh=[int]($scale*$src.Height)
   $x=[int](2+$j*$cell+($cell-$dw)/2);$y=[int](($h-$dh)/2)
   $g.DrawImage($src,[Drawing.Rectangle]::new($x,$y,$dw,$dh))
  }
  $edge=[Drawing.Rectangle]::new(0,[int]($h*.72),$w,$h-[int]($h*.72))
  $fade=[Drawing.Drawing2D.LinearGradientBrush]::new($edge,[Drawing.Color]::FromArgb(0,20,19,17),[Drawing.Color]::FromArgb(150,20,19,17),[Drawing.Drawing2D.LinearGradientMode]::Vertical);$g.FillRectangle($fade,$edge);$fade.Dispose()
  if($state -gt 0){$alpha=@(0,24,42,90)[$state];$tint=if($state -eq 1){[Drawing.Color]::FromArgb($alpha,230,220,195)}else{[Drawing.Color]::FromArgb($alpha,0,0,0)};$b=[Drawing.SolidBrush]::new($tint);$g.FillRectangle($b,1,1,$w-2,$h-2);$b.Dispose()}
  $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(99,90,69),1);$g.DrawRectangle($pen,0,0,$w-1,$h-1);$pen.Dispose()
 }finally{$g.Dispose()}
 try{return ,(EncodeTga $img)}finally{$img.Dispose()}
}
try{
 foreach($e in $old.Entries){if(!$e.Name){continue};$o=$zip.CreateEntry($e.FullName,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();$d=$o.Open();try{$s.CopyTo($d)}finally{$s.Dispose();$d.Dispose()}}
 foreach($r in $rows){foreach($d in @('unit_icon','unit_icon_small','portrait_squad')){
  $lines=@('{bitmap')
  foreach($state in 0..3){$name="$($r.Id)_$($state.ToString('00')).tga";WriteEntry "$prefix$d/$name" (BuildCard $r $d $state);$lines+=(' {frame "'+$name+'"}')}
  $lines+='}';WriteEntry "$prefix$d/$($r.Id).ebm" ([Text.Encoding]::UTF8.GetBytes(($lines -join [Environment]::NewLine)))
 }}
}finally{$zip.Dispose();$old.Dispose();$source.Dispose();$set.Dispose();foreach($im in $bitmaps.Values){$im.Dispose()}}
$z=[IO.Compression.ZipFile]::OpenRead($outPath);$validated=0
try{
 foreach($r in $rows){foreach($d in @('unit_icon','unit_icon_small','portrait_squad')){
  $alias=$z.GetEntry("$prefix$d/$($r.Id).ebm");if(!$alias){throw "Missing generated EBM $($r.Id)"}
  $text=[Text.Encoding]::UTF8.GetString((ReadBytes $alias));$frames=[regex]::Matches($text,'\{frame "([^"]+)"\}')
  if($frames.Count -ne 4){throw 'Wrong EBM state count'}
  foreach($m in $frames){$e=$z.GetEntry("$prefix$d/"+$m.Groups[1].Value);if(!$e){throw 'Missing native state'};$b=ReadBytes $e
   if($b.Length -ne (44+4*$dims[$d][0]*$dims[$d][1]) -or [BitConverter]::ToUInt16($b,12) -ne $dims[$d][0] -or [BitConverter]::ToUInt16($b,14) -ne $dims[$d][1]){throw 'Wrong native frame dimensions'}
   $img=DecodeTga $b;try{if($e.Name.EndsWith('_00.tga') -and $d -ne 'unit_icon_small'){$img.Save((Join-Path $Output "$d-$($r.Id).png"),[Drawing.Imaging.ImageFormat]::Png)}}finally{$img.Dispose()};$validated++
  }
 }}
}finally{$z.Dispose()}
$report|Export-Csv (Join-Path $Output 'character-art-sources.csv') -NoTypeInformation -Encoding utf8
[pscustomobject]@{UnitIds=$rows.Count;NativeFramesValidated=$validated;NewArchiveEntries=$rows.Count*15;ArchiveBytes=(Get-Item $outPath).Length;ExactPortraitOnly=$true}|ConvertTo-Json|Set-Content (Join-Path $Output 'art-validation.json')
Get-Content (Join-Path $Output 'art-validation.json')
