
param(
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$SkirmishResource,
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
$aliases=@{}
$sides=@('aus','bel','bul','eng','fra','ger','ita','rus','srb','tur')
$groups=@('inf1','inf1b','inf1c','empl')
$dims=@{unit_icon=@(144,72);unit_icon_small=@(112,48)}
$manifest=Import-Csv $TabManifest
$tabIds=@{};$tabLabels=@{}
foreach($r in $manifest){$key="$($r.Side)|$($r.Button)";if(!$tabIds.ContainsKey($key)){$tabIds[$key]=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)};[void]$tabIds[$key].Add($r.Id);$tabLabels[$key]=$r.Label}
foreach($side in $sides){
 foreach($group in 'inf1','inf1b','inf1c'){foreach($id in @(($group+'('+$side+')'),($group+'_menu('+$side+')'))){$aliases[$id]=@($side,$group)}}
 $aliases["support_menu($side)"]=@($side,'empl');$tabLabels["$side|empl"]='ART'
}
$rows=@{}
$unitsPath=Join-Path $SkirmishResource 'set\multiplayer\units\ww1_skirmish'
foreach($f in Get-ChildItem $unitsPath -Recurse -Filter 'units_*.set' | Sort-Object FullName){
 $side=$f.BaseName.Substring(6);$raw=[IO.File]::ReadAllText($f.FullName)
 foreach($m in [regex]::Matches($raw,'(?ms)^\{"([^"]+)"\s*\{charge.*?\{content "([^"]+)"\}.*?\{button "([^"]+)"\}.*?^\}')){
  $id=$m.Groups[1].Value;$rows[$id]=[pscustomobject]@{Id=$id;Content=$m.Groups[2].Value;Button=$m.Groups[3].Value;Side=$side}
 }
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
function Score($row,[string]$g){
 $n=$row.Id.ToLowerInvariant();$v=0; if($g -in @('tanks','vehicles','empl')){foreach($ext in 'png','tga'){if($up.GetEntry("interface/scene/unit_icon/$($row.Id)_00.$ext")){$v+=100;break}}}
 switch($g){
  'inf1' {if($n -match 'inf_reg|infantry|infanterie|rifle|grenadier|line_|fusilier'){$v+=30};if($n -match 'landwehr|landsturm|volunteer|reserve|garde_civique|colonial|mounted|cavalry|cossack|hussar|ulanen|tirailleur|foreign|morocco|algeria|rus_volunteer'){$v-=25};if($n -match '_1_con_15|_1_con_16'){$v+=10};$v+=([regex]::Matches($row.Content,'mp/').Count*4)}
  'inf2' {if($n -match 'engineer|sapper|pionier'){$v+=40};if($n -match 'medic|medical|sanitar'){$v+=15};if($n -match 'officer|sniper'){$v-=15};if($n -match '_1_'){$v+=10}}
  'empl' {if($n -match 'how|cannon|canon|canone|cannone|obice|schneider|75mm|76mm|77mm|fieldgun'){$v+=40};if($n -notmatch '^squad_'){$v+=25};if($n -match 'shield|base|convoy'){$v-=10}}
  'vehicles' {if($n -match 'truck|berliet|renaultag|fiat15|opel|dodge|lanchester|armou?red|austin|putilov|wanderer'){$v+=45};if($n -match 'wagon|transport|cart'){$v+=15};if($n -match 'crate|ammo|plane|bleriot|nieuport|albatros|fokker|sopwith|mule|horse_wild'){$v-=30};if($n -notmatch '^squad_'){$v+=10}}
  'tanks' {if($n -match 'renault.ft17|a7v|mark[_-]?(iv|b)|mk[_-]?(iv|5|viii)|fiat2000|char_2c'){$v+=50};if($n -match 'early|late|whippet|schneider|chamond'){$v+=15};if($n -match 'beute|capture|gun_carrier'){$v-=10}}
  'doctrine' {if($n -match 'officer'){$v+=60};if($n -match '_1_con_15|_1_con_16|_1_con_14'){$v+=10};if($n -match 'ind|sco|legion|colonial|algeria'){$v-=15}}
 }
 return $v
}
$report=[Collections.Generic.List[object]]::new()
$picks=@{}
foreach($side in $sides){foreach($g in $groups){
 $eligible=@(if($g -eq 'empl'){$rows.Values|Where {$_.Side -eq $side -and $_.Button -eq $g}|Sort-Object @{E={Score $_ $g};Descending=$true},Id}else{$ids=$tabIds["$side|$g"];if(!$ids){throw "Missing tab manifest $side $g"};$rows.Values|Where {$_.Side -eq $side -and $ids.Contains($_.Id)}|Sort-Object @{E={Score $_ 'inf1'};Descending=$true},Id})
 $fallback=$false
 if(!$eligible.Count){throw "No assigned local art unit for $side $g"}
 # Use one actual representative category card; a second distinct troop/vehicle image can be introduced later.
 $pick=$eligible[0];$picks["$side|$g"]=$pick
 $report.Add([pscustomobject]@{Faction=$side;Category=$g;ArtUnit=$pick.Id;OwnFaction=(!$fallback);ArtFaction=$pick.Side})
}}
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
 $pk="$side|$g";if($artCache.ContainsKey($pk)){return $artCache[$pk]}
 $id=$picks[$pk].Id
 $d=if($g -eq 'doctrine'){'portrait_squad'}else{'unit_icon'}
 $e=$old.GetEntry("$prefix$d/$($id)_00.tga");if(!$e){throw "Missing V7 art $id"}
 $bmp=DecodeTga (ReadBytes $e);$artCache[$pk]=$bmp;return $bmp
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
  if($i -eq 0 -and $id -in @('inf1(fra)','inf1b(fra)','inf1c(fra)','inf1(eng)','inf1b(eng)','inf1c(eng)','inf1(bel)','inf1b(bel)','inf1c(bel)','support_menu(fra)')){$bmp=DecodeTga $b;try{$bmp.Save((Join-Path $Output "$d-$id.png"),[Drawing.Imaging.ImageFormat]::Png)}finally{$bmp.Dispose()}}
 }}}
}finally{$z.Dispose()}
[pscustomobject]@{CategoryIds=$aliases.Count;Frames=$validated;DistinctDesigns=$frameCache.Count;FallbackCategories=@($report|Where {!$_.OwnFaction}).Count;ArchiveBytes=(Get-Item $outPath).Length}|ConvertTo-Json|Set-Content (Join-Path $Output 'validation.json')
Get-Content (Join-Path $Output 'validation.json')
