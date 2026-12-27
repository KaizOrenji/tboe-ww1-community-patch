
param(
 [Parameter(Mandatory)][string]$ModResource,

 [Parameter(Mandatory)][string]$InputArchive,
 [Parameter(Mandatory)][string]$Output,
 [Parameter(Mandatory)][string]$TabManifest
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
[IO.Directory]::CreateDirectory($Output)|Out-Null
$outPath=Join-Path $Output 'interface.pak';if(Test-Path -LiteralPath $outPath){throw 'Use a new archive output'}
$up=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
$old=[IO.Compression.ZipFile]::OpenRead($InputArchive)
$zip=[IO.Compression.ZipFile]::Open($outPath,[IO.Compression.ZipArchiveMode]::Create)
$prefix='interface/scene/'
$aliases=@{};$dims=@{unit_icon=@(144,72);unit_icon_small=@(112,48)};$manifest=@(Import-Csv $TabManifest);$tabLabels=@{};$picks=@{};$report=[Collections.Generic.List[object]]::new()
foreach($group in ($manifest|Group-Object Side,Button)){$items=@($group.Group);$side=$items[0].Side;$button=$items[0].Button;$key="$side|$button";$tabLabels[$key]=$items[0].Label;foreach($suffix in '', '_menu'){$aliases[($button+$suffix+'('+$side+')')]=@($side,$button)}
 $eligible=@($items|Where-Object {$up.GetEntry("interface/scene/unit_icon/$($_.Asset)_00.png") -or $old.GetEntry("interface/scene/unit_icon/$($_.Id)_00.tga")}|Sort-Object @{E={
 $v=0;if($up.GetEntry("interface/scene/unit_icon/$($_.Asset)_00.png")){$v+=100};if($_.Button-eq'vehicles'){if($_.Asset-match 'truck|berliet|fordt|austro.fiat|austin2.3.transport|russo-balt|transport|fiat15|opel|renault|wanderer'){$v+=90};if($_.Asset-match 'wagon_army_small_supply|wagon_army_transp3'){$v+=35};if($_.Asset-match 'mule|horse|crate|ammo|shell|mortar|bleriot|fokker|sopwith|air|plane'){$v-=50}};if($_.Button-eq'vehicles2' -and $_.Asset-match 'armored_car|charon|peugeot|erhardt|lancia|romfell|russo_balt'){$v+=30};$v
 };Descending=$true},Asset,Id)
 if(!$eligible.Count){throw "No native art representative $side/$button"};$pick=$eligible[0];$picks[$key]=$pick;$report.Add([pscustomobject]@{Faction=$side;Category=$button;ArtUnit=$pick.Id;Asset=$pick.Asset;OwnFaction=$true;ArtFaction=$side;ArtSource=$(if($up.GetEntry("interface/scene/unit_icon/$($pick.Asset)_00.png")){'ExactAssetPNG'}else{'ExistingNativePurchaseCard'})})
}
function ReadBytes($e){$s=$e.Open();try{$m=[IO.MemoryStream]::new();try{$s.CopyTo($m);return ,$m.ToArray()}finally{$m.Dispose()}}finally{$s.Dispose()}}
function DecodeTga([byte[]]$b){
 $w=[BitConverter]::ToUInt16($b,12);$h=[BitConverter]::ToUInt16($b,14)
 if($b[2] -ne 2 -or $b[16] -ne 32 -or $w -lt 2 -or $h -lt 2 -or $b.Length -lt 18+4*$w*$h){throw 'Invalid native TGA'}
 $img=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$l=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::WriteOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){$srcY=if($b[17] -band 32){$y}else{$h-1-$y};[Runtime.InteropServices.Marshal]::Copy($b,18+$srcY*$w*4,[IntPtr]::Add($l.Scan0,$y*$l.Stride),$w*4)}}finally{$img.UnlockBits($l)}
 return $img
}
function EncodeTga([Drawing.Bitmap]$img){
 $w=$img.Width;$h=$img.Height;$b=[byte[]]::new(44+4*$w*$h);$b[2]=2;[Array]::Copy([BitConverter]::GetBytes([uint16]$w),0,$b,12,2);[Array]::Copy([BitConverter]::GetBytes([uint16]$h),0,$b,14,2);$b[16]=32;$b[17]=8
 $lock=$img.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($lock.Scan0,$y*$lock.Stride),$b,18+($h-1-$y)*$w*4,$w*4)}}finally{$img.UnlockBits($lock)}
 $footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);return ,$b
}
function WriteEntry($name,[byte[]]$b){$e=$zip.CreateEntry($name,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();try{$s.Write($b,0,$b.Length)}finally{$s.Dispose()}}
# Desaturation/bronze toning transforms only locally loaded pictures.
$artMatrix=[Drawing.Imaging.ColorMatrix]::new()
$artMatrix.Matrix00=.62;$artMatrix.Matrix01=.10;$artMatrix.Matrix02=.10
$artMatrix.Matrix10=.23;$artMatrix.Matrix11=.67;$artMatrix.Matrix12=.23
$artMatrix.Matrix20=.10;$artMatrix.Matrix21=.10;$artMatrix.Matrix22=.54
$artMatrix.Matrix33=1;$artMatrix.Matrix44=1
$artAttrs=[Drawing.Imaging.ImageAttributes]::new();$artAttrs.SetColorMatrix($artMatrix)
$flagMatrix=[Drawing.Imaging.ColorMatrix]::new()
$flagMatrix.Matrix00=.24;$flagMatrix.Matrix01=.24;$flagMatrix.Matrix02=.24
$flagMatrix.Matrix10=.45;$flagMatrix.Matrix11=.45;$flagMatrix.Matrix12=.45
$flagMatrix.Matrix20=.08;$flagMatrix.Matrix21=.08;$flagMatrix.Matrix22=.08
$flagMatrix.Matrix33=.78;$flagMatrix.Matrix44=1
$flagAttrs=[Drawing.Imaging.ImageAttributes]::new();$flagAttrs.SetColorMatrix($flagMatrix)
$flagCache=@{};$artCache=@{};$frameCache=@{}
function FlagBitmap($side){
 if($flagCache.ContainsKey($side)){return $flagCache[$side]}
 $e=$up.GetEntry("interface/pages/multi/flag_$side.png");if(!$e){throw "Missing WW1 flag $side"}
 $ms=[IO.MemoryStream]::new((ReadBytes $e));try{$im=[Drawing.Image]::FromStream($ms,$true,$true);try{$bmp=[Drawing.Bitmap]::new($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}
 $flagCache[$side]=$bmp;return $bmp
}
function ArtBitmap($side,$g){
 $pk="$side|$g";if($artCache.ContainsKey($pk)){return $artCache[$pk]};$pick=$picks[$pk];$e=$up.GetEntry("interface/scene/unit_icon/$($pick.Asset)_00.png");if($e){$ms=[IO.MemoryStream]::new((ReadBytes $e));try{$im=[Drawing.Image]::FromStream($ms,$true,$true);try{$bmp=[Drawing.Bitmap]::new($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}}else{$e=$old.GetEntry("interface/scene/unit_icon/$($pick.Id)_00.tga");if(!$e){throw "Missing native purchase icon $($pick.Id)"};$bmp=DecodeTga (ReadBytes $e)};$artCache[$pk]=$bmp;return $bmp
}
function Render($d,$side,$group,$state){
 $key="$d|$side|$group|$state";if($frameCache.ContainsKey($key)){return ,$frameCache[$key]}
 $w=$dims[$d][0];$h=$dims[$d][1];$left=[int]($w*.235);$art=[Drawing.Rectangle]::new($left+2,2,$w-$left-4,$h-4)
 $bmp=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp)
 try{
  $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::HighQuality;$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$g.Clear([Drawing.Color]::FromArgb(26,24,21))
  # Charcoal and worn olive field, matching the native restrained game UI.
  $bg=[Drawing.Drawing2D.LinearGradientBrush]::new([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Color]::FromArgb(73,68,57),[Drawing.Color]::FromArgb(21,19,17),[Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
  try{$g.FillRectangle($bg,0,0,$w,$h)}finally{$bg.Dispose()}
  $img=ArtBitmap $side $group
  # The source card's own 1px decorative border is removed. Crop to the native art compartment aspect ratio.
  $sw=$img.Width-4;$sh=$img.Height-4
  if($group -eq 'doctrine'){
   $cropW=$sw;$cropH=[Math]::Min($sh,[int]($cropW*$art.Height/$art.Width));$sx=2;$sy=2+[int]([Math]::Max(0,($sh-$cropH)*.12))
  }else{
   $cropH=$sh;$cropW=[Math]::Min($sw,[int]($cropH*$art.Width/$art.Height));$sx=[int](2+($sw-$cropW)/2);$sy=2
  }
  $g.DrawImage($img,$art,$sx,$sy,$cropW,$cropH,[Drawing.GraphicsUnit]::Pixel,$artAttrs)
  # Feather left and bottom edge into the dark menu, rather than a hard pasted rectangle.
  $edge=[Drawing.Rectangle]::new($art.X,$art.Y,[Math]::Max(3,[int]($art.Width*.14)),$art.Height)
  $fade=[Drawing.Drawing2D.LinearGradientBrush]::new($edge,[Drawing.Color]::FromArgb(185,27,25,22),[Drawing.Color]::FromArgb(0,27,25,22),[Drawing.Drawing2D.LinearGradientMode]::Horizontal);$g.FillRectangle($fade,$edge);$fade.Dispose()
  $bottom=[Drawing.Rectangle]::new($art.X,[int]($h*.68),$art.Width,$h-[int]($h*.68))
  $fade=[Drawing.Drawing2D.LinearGradientBrush]::new($bottom,[Drawing.Color]::FromArgb(0,20,19,17),[Drawing.Color]::FromArgb(215,20,19,17),[Drawing.Drawing2D.LinearGradientMode]::Vertical);$g.FillRectangle($fade,$bottom);$fade.Dispose()
  # Native art has a narrow diagonally hatched faction stripe. WW1 flag is displayed muted, not as a colour-only signal.
  $strip=[Drawing.Rectangle]::new(2,2,$left-3,$h-4)
  $hatch=[Drawing.Drawing2D.HatchBrush]::new([Drawing.Drawing2D.HatchStyle]::ForwardDiagonal,[Drawing.Color]::FromArgb(45,42,37),[Drawing.Color]::FromArgb(31,29,25));$g.FillRectangle($hatch,$strip);$hatch.Dispose()
  $divider=[Drawing.Pen]::new([Drawing.Color]::FromArgb(90,83,68),1);$g.DrawLine($divider,$left,2,$left,$h-3);$divider.Dispose()
  $flag=FlagBitmap $side;$fw=$left-8;$fh=[int]([Math]::Min($h*.35,$fw*$flag.Height/$flag.Width))
  $fy=[int](($h-$fh)/2);$g.DrawImage($flag,[Drawing.Rectangle]::new([int](($left-$fw)/2),$fy,$fw,$fh),0,0,$flag.Width,$flag.Height,[Drawing.GraphicsUnit]::Pixel,$flagAttrs)
  # Subtle label below the actual picture: deliberately subordinate to native-style artwork.
  $font=[Drawing.Font]::new('Arial Narrow',[single]([Math]::Max(9,[Math]::Floor($h*.19))),[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
  $fmt=[Drawing.StringFormat]::new();$fmt.Alignment=[Drawing.StringAlignment]::Far;$fmt.LineAlignment=[Drawing.StringAlignment]::Far;$fmt.FormatFlags=[Drawing.StringFormatFlags]::NoWrap
  $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(214,211,195));try{$g.DrawString($tabLabels["$side|$group"],$font,$brush,[Drawing.RectangleF]::new($left+3,0,$w-$left-7,$h-3),$fmt)}finally{$brush.Dispose();$fmt.Dispose();$font.Dispose()}
  # Distinct states use luminance and border weight rather than relying on hue.
  if($state -eq 1){$b=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(21,230,220,195));$g.FillRectangle($b,2,2,$w-4,$h-4);$b.Dispose()}
  if($state -eq 2){$b=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(30,0,0,0));$g.FillRectangle($b,2,2,$w-4,$h-4);$b.Dispose()}
  if($state -eq 3){$b=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(86,0,0,0));$g.FillRectangle($b,2,2,$w-4,$h-4);$b.Dispose()}
  $border=[Drawing.Pen]::new($(if($state -in 1,2){[Drawing.Color]::FromArgb(188,174,134)}else{[Drawing.Color]::FromArgb(95,87,68)}),$(if($state -in 1,2){2}else{1}));$g.DrawRectangle($border,1,1,$w-3,$h-3);$border.Dispose()
 }finally{$g.Dispose()}
 try{$bytes=EncodeTga $bmp}finally{$bmp.Dispose()};$frameCache[$key]=$bytes;return ,$bytes
}
try{
 # Only the category TGA entries are replaced; EBM aliases and all unit data/images remain byte-identical.
 foreach($e in $old.Entries){
  if(!$e.Name){continue}
  if($e.FullName -match '^interface/scene/(unit_icon|unit_icon_small)/(.+)_0([0-3])\.tga$' -and $aliases.ContainsKey($Matches[2])){continue}
  $o=$zip.CreateEntry($e.FullName,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();$d=$o.Open();try{$s.CopyTo($d)}finally{$s.Dispose();$d.Dispose()}
 }
 foreach($id in ($aliases.Keys|Sort-Object)){
  $side,$group=$aliases[$id]
   foreach($d in @('unit_icon','unit_icon_small')){
  $lines=@('{bitmap')
  foreach($i in 0..3){
   $stem="$($id)_$($i.ToString('00')).tga";$name="$prefix$d/$stem"
   # support_menu is the engine's exact doctrine-preview emplacements key; reuse native V8 art unchanged.
   if($id -like 'support_menu(*)'){$e=$old.GetEntry("$prefix$d/empl($side)_$($i.ToString('00')).tga");if(!$e){throw "Missing V8 support artwork $side"};WriteEntry $name (ReadBytes $e)}
   else{WriteEntry $name (Render $d $side $group $i)}
   $lines+=(' {frame "'+$stem+'"}')
  }
  $lines+='}';$alias="$prefix$d/$id.ebm";if(!$old.GetEntry($alias)){WriteEntry $alias ([Text.Encoding]::UTF8.GetBytes(($lines -join [Environment]::NewLine)))}
 }
 }
}finally{$zip.Dispose();$old.Dispose();$up.Dispose();$artAttrs.Dispose();$flagAttrs.Dispose();foreach($im in $flagCache.Values){$im.Dispose()};foreach($im in $artCache.Values){$im.Dispose()}}
$report|Export-Csv (Join-Path $Output 'category-art-sources.csv') -NoTypeInformation
# Re-open final packed archive and decode selected actual output images for the visual report.
$z=[IO.Compression.ZipFile]::OpenRead($outPath);$validated=0
try{
 foreach($id in $aliases.Keys){foreach($d in 'unit_icon','unit_icon_small'){$alias=$z.GetEntry("$prefix$d/$id.ebm");if(!$alias){throw "Missing native alias $id"};$w=$dims[$d][0];$h=$dims[$d][1];foreach($i in 0..3){
  $e=$z.GetEntry("$prefix$d/$($id)_$($i.ToString('00')).tga")
  if(!$e -or $e.Length -ne (44+4*$w*$h)){throw "Mismatched native frame $id"}
  $b=ReadBytes $e;if($b[2] -ne 2 -or [BitConverter]::ToUInt16($b,12) -ne $w -or [BitConverter]::ToUInt16($b,14) -ne $h -or $b[16] -ne 32 -or $b[17] -ne 8){throw "Mismatched header $id"};$validated++
  if($i -eq 0 -and $id -in @('vehicles(fra)','vehicles2(fra)','vehicles(eng)','vehicles2(eng)','vehicles(rus)','vehicles2(rus)','vehicles(bel)','vehicles2(bel)')){$bmp=DecodeTga $b;try{$bmp.Save((Join-Path $Output "$d-$id.png"),[Drawing.Imaging.ImageFormat]::Png)}finally{$bmp.Dispose()}}
 }}}
}finally{$z.Dispose()}
[pscustomobject]@{CategoryIds=$aliases.Count;Frames=$validated;DistinctDesigns=$frameCache.Count;FallbackCategories=@($report|Where {!$_.OwnFaction}).Count;ArchiveBytes=(Get-Item $outPath).Length}|ConvertTo-Json|Set-Content (Join-Path $Output 'validation.json')
Get-Content (Join-Path $Output 'validation.json')
