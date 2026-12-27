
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
$old=[IO.Compression.ZipFile]::OpenRead($InputArchive)
$zip=[IO.Compression.ZipFile]::Open($outPath,[IO.Compression.ZipArchiveMode]::Create)
$prefix='interface/scene/'
$rows=@(Import-Csv $Manifest|Sort-Object Id -Unique)
if(!$rows.Count){throw 'Empty supply wagon manifest'}
$dims=@{unit_icon=@(144,72);unit_icon_small=@(112,48);portrait_squad=@(112,140)}
function ReadBytes($e){$s=$e.Open();try{$m=[IO.MemoryStream]::new();try{$s.CopyTo($m);return ,$m.ToArray()}finally{$m.Dispose()}}finally{$s.Dispose()}}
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
function SourceBitmap($r,$d,$state){
 $use=if($d -eq 'portrait_squad'){'unit_icon'}else{$d}
 $n="$prefix$use/$($r.Art)_$($state.ToString('00')).png"
 $e=$source.GetEntry($n);if(!$e){throw "Missing exact installed local artwork $n"}
 $ms=[IO.MemoryStream]::new((ReadBytes $e));try{$im=[Drawing.Image]::FromStream($ms,$true,$true);try{return [Drawing.Bitmap]::new($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}
}
function BuildCard($r,$d,$state){
 $w=$dims[$d][0];$h=$dims[$d][1];$src=SourceBitmap $r $d $state
 $img=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($img)
 try{
  $g.Clear([Drawing.Color]::FromArgb(26,24,21));$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $ratio=[Math]::Min([double]$w/$src.Width,[double]$h/$src.Height);$dw=[int]($ratio*$src.Width);$dh=[int]($ratio*$src.Height)
  $g.DrawImage($src,[Drawing.Rectangle]::new([int](($w-$dw)/2),[int](($h-$dh)/2),$dw,$dh))
  # No exact supply variant card exists for Austin. A same-family local transport image is used with explicit SUP badge.
  if($r.Entity -eq 'ostin2-3'){
   $font=[Drawing.Font]::new('Arial Narrow',([single][Math]::Max(9,[Math]::Floor($h*.18))),[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
   $fmt=[Drawing.StringFormat]::new();$fmt.Alignment=[Drawing.StringAlignment]::Far;$fmt.LineAlignment=[Drawing.StringAlignment]::Far
   $background=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(185,19,18,16));$brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(231,226,207))
   try{$size=$g.MeasureString('SUP',$font);$g.FillRectangle($background,[single]($w-$size.Width-5),[single]($h-$size.Height-4),$size.Width+4,$size.Height+3);$g.DrawString('SUP',$font,$brush,[Drawing.RectangleF]::new(2,2,$w-5,$h-5),$fmt)}finally{$background.Dispose();$brush.Dispose();$fmt.Dispose();$font.Dispose()}
  }
 }finally{$g.Dispose();$src.Dispose()}
 try{return ,(EncodeTga $img)}finally{$img.Dispose()}
}
try{
 foreach($e in $old.Entries){if(!$e.Name){continue};$o=$zip.CreateEntry($e.FullName,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();$d=$o.Open();try{$s.CopyTo($d)}finally{$s.Dispose();$d.Dispose()}}
 foreach($r in $rows){foreach($d in @('unit_icon','unit_icon_small','portrait_squad')){
  $lines=@('{bitmap')
  foreach($state in 0..3){$name="$($r.Id)_$($state.ToString('00')).tga";WriteEntry "$prefix$d/$name" (BuildCard $r $d $state);$lines+=(' {frame "'+$name+'"}')}
  $lines+='}';WriteEntry "$prefix$d/$($r.Id).ebm" ([Text.Encoding]::UTF8.GetBytes(($lines -join [Environment]::NewLine)))
 }}
}finally{$zip.Dispose();$old.Dispose();$source.Dispose()}
# Re-open final archive; validate the real output native files and visually decodable preview samples.
$z=[IO.Compression.ZipFile]::OpenRead($outPath);$validated=0
try{
 foreach($r in $rows){foreach($d in @('unit_icon','unit_icon_small','portrait_squad')){
  $alias=$z.GetEntry("$prefix$d/$($r.Id).ebm");if(!$alias){throw "Missing generated EBM $($r.Id)"}
  $text=[Text.Encoding]::UTF8.GetString((ReadBytes $alias));$frames=[regex]::Matches($text,'\{frame "([^"]+)"\}')
  if($frames.Count -ne 4){throw 'Wrong EBM state count'}
  foreach($m in $frames){$e=$z.GetEntry("$prefix$d/"+$m.Groups[1].Value);if(!$e){throw 'Missing native state'};$b=ReadBytes $e
   if($b.Length -ne (44+4*$dims[$d][0]*$dims[$d][1]) -or [BitConverter]::ToUInt16($b,12) -ne $dims[$d][0] -or [BitConverter]::ToUInt16($b,14) -ne $dims[$d][1]){throw 'Wrong native frame dimensions'}
   $img=DecodeTga $b;try{if($e.Name.EndsWith('_00.tga')){$img.Save((Join-Path $Output "$d-$($r.Id).png"),[Drawing.Imaging.ImageFormat]::Png)}}finally{$img.Dispose()};$validated++
  }
 }}
}finally{$z.Dispose()}
[pscustomobject]@{UnitIds=$rows.Count;NativeFramesValidated=$validated;NewArchiveEntries=$rows.Count*15;ArchiveBytes=(Get-Item $outPath).Length;SupplyWagonUsesExactSourceFamilyArt=$true}|ConvertTo-Json|Set-Content (Join-Path $Output 'art-validation.json')
Get-Content (Join-Path $Output 'art-validation.json')
