param([Parameter(Mandatory)][string]$Lab,[Parameter(Mandatory)][string]$ModResource)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
$z=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
$map=@{}; foreach($e in $z.Entries){$map[$e.FullName.ToLowerInvariant()]=$e}
$root=Join-Path $Lab 'icon-patch-v2\resource\interface\scene'
$dirs=@('unit_icon','unit_icon_small','portrait_squad')
foreach($d in $dirs){New-Item -ItemType Directory -Force -Path (Join-Path $root $d)|Out-Null}
$sourceBase='interface/scene'
function Find-Frame([string]$d,[string]$id){$key="$sourceBase/$d/$($id)_00.png".ToLowerInvariant();if($map.ContainsKey($key)){return $key}}
function Has-Icon([string]$d,[string]$id){foreach($ext in @('png','tga')){if($map.ContainsKey("$sourceBase/$d/$($id)_00.$ext".ToLowerInvariant())){return $true}};return $map.ContainsKey("$sourceBase/$d/$id.ebm".ToLowerInvariant())}
function Find-Breed([string]$breed){
 $parts=$breed.Split('/');if($parts.Count -ne 4){return $null};$name=$parts[-1];$year=$parts[2].Substring(2)
 $variants=@($name,($name.Replace('cyclistes','ciclistes').Replace('curassier','crurassier')))|Select-Object -Unique
 foreach($yy in @($year,'18','16','15','14','17')|Select-Object -Unique){foreach($n in $variants){
   $key="$sourceBase/portrait/$($yy)_$n.png".ToLowerInvariant();if($map.ContainsKey($key)){return $key}
   $key="$sourceBase/squad/$($yy)_$($n)_00.png".ToLowerInvariant();if($map.ContainsKey($key)){return $key}
 }}
}
function Find-Vehicle([string]$id,[string]$side){
 $base=$id -replace '\([a-z]+\)$','';$generic=$base -replace "_$side$",''
 foreach($n in @($base,$generic)|Select-Object -Unique){foreach($d in @('unit_icon','unit_iconn','unit_icon_small','portrait_squad')){$f=Find-Frame $d $n;if($f){return $f}}}
}
$rows=@{}
$unitsPath=Join-Path $Lab 'patch\resource\set\multiplayer\units\ww1_skirmish'
foreach($f in Get-ChildItem $unitsPath -Recurse -Filter 'units_*.set' | Sort-Object FullName){
 $side=$f.BaseName.Substring(6);$text=Get-Content $f.FullName -Raw
 foreach($m in [regex]::Matches($text,'(?ms)^\{"([^"]+)"\s*\{charge.*?\{content "([^"]+)"\}.*?\{button "([^"]+)"\}.*?^\}')){
   $id=$m.Groups[1].Value;$rows[$id]=[pscustomobject]@{Id=$id;Content=$m.Groups[2].Value;Button=$m.Groups[3].Value;Side=$side}
 }
}
$images=@{}; $frameCache=@{}; $aliasCount=0; $categoryCount=0; $fallbackCount=0
function Get-Bitmap([string]$key){
 if(-not $images.ContainsKey($key)){$e=$map[$key];if(-not $e){return $null};$st=$e.Open();try{$im=[System.Drawing.Image]::FromStream($st);$images[$key]=[System.Drawing.Bitmap]::new($im);$im.Dispose()}finally{$st.Dispose()}}
 return $images[$key]
}
function Get-Sources($row){
 $breedRefs=@([regex]::Matches($row.Content,'mp/[^:\s\)\("]+') | ForEach-Object {$_.Value}|Select-Object -Unique)
 $breedImages=@(foreach($b in $breedRefs){$srcimg=Find-Breed $b;if($srcimg){$srcimg}})
 $breedImages=@($breedImages | Select-Object -Unique | Select-Object -First 3)
 $vehicleTokens=@(($row.Content -replace 'mp/[^\s\)]+','' -split '[()\s]+'|Where-Object {$_})|ForEach-Object {if($_ -eq '*'){$row.Id}else{$_}})
 if($row.Button -eq 'empl'){[array]::Reverse($vehicleTokens)}
 $vehicleImages=@(foreach($v in $vehicleTokens){$key=Find-Vehicle $v $row.Side;if($key){$key}})
 if($row.Button -in @('inf1','inf2') -and $breedImages.Count){return $breedImages}
 if($vehicleImages.Count){return @($vehicleImages | Select-Object -Unique | Select-Object -First 1)}
 if($breedImages.Count){return $breedImages}
}
$sourceFor=@{}
foreach($row in $rows.Values){ $sourceFor[$row.Id]=@(Get-Sources $row) }
$fallback=@{}
foreach($row in ($rows.Values|Sort-Object Id)){
 $key="$($row.Side):$($row.Button)";if(-not $fallback.ContainsKey($key) -and $sourceFor[$row.Id].Count -gt 0){$fallback[$key]=@($sourceFor[$row.Id])}
 if(-not $fallback.ContainsKey($row.Button) -and $sourceFor[$row.Id].Count -gt 0){$fallback[$row.Button]=@($sourceFor[$row.Id])}
}
$labels=@{inf1='INF';inf2='SUP';empl='ART';vehicles='VEH';tanks='CHAR';doctrine='DOC'}
function New-FrameSet([string]$d,[string[]]$keys,[string]$label){
 $w=144;$h=72;if($d -eq 'unit_icon_small'){$w=112;$h=48}elseif($d -eq 'portrait_squad'){$w=112;$h=140}
 $cacheKey="$d|$($keys -join '|')|$label";if($frameCache.ContainsKey($cacheKey)){return $frameCache[$cacheKey]}
 $hash=[Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes($cacheKey))).Substring(0,16).ToLowerInvariant()
 $stem="ww1polish_$hash";$dir=Join-Path $root $d;$bmp=[System.Drawing.Bitmap]::new($w,$h)
 try{
   $g=[System.Drawing.Graphics]::FromImage($bmp)
   try{
    $g.Clear([System.Drawing.Color]::FromArgb(27,25,20));$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $imgs=@(foreach($key in $keys){$i=Get-Bitmap $key;if($i){$i}})
    if($imgs.Count -gt 0){
      if($d -eq 'portrait_squad'){$imgs=@($imgs[0])};$n=$imgs.Count
      for($ix=0;$ix -lt $n;$ix++){
       $img=$imgs[$ix];$cellW=[math]::Floor(($w-4)/$n);$cellH=$h-5;$scale=[math]::Min($cellW/$img.Width,$cellH/$img.Height)
       $dw=[int]($img.Width*$scale);$dh=[int]($img.Height*$scale);$x=[int](2+$ix*$cellW+($cellW-$dw)/2);$y=[int](2+($cellH-$dh)/2)
       $g.DrawImage($img,$x,$y,$dw,$dh)
      }
    }else{
      $font=[System.Drawing.Font]::new('Arial',([Math]::Max(12,[Math]::Floor($h*0.25))),[System.Drawing.FontStyle]::Bold);$brush=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(236,226,194))
      try{$sz=$g.MeasureString($label,$font);$g.DrawString($label,$font,$brush,([single](($w-$sz.Width)/2)),([single](($h-$sz.Height)/2)))}finally{$brush.Dispose();$font.Dispose()}
    }
    $pen=[System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(145,119,72),1);try{$g.DrawRectangle($pen,0,0,$w-1,$h-1)}finally{$pen.Dispose()}
   }finally{$g.Dispose()}
   for($state=0;$state -lt 4;$state++){
    $frame=[System.Drawing.Bitmap]::new($bmp);$fg=[System.Drawing.Graphics]::FromImage($frame)
    try{
      if($state -eq 1){$b=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(30,255,245,210));$fg.FillRectangle($b,1,1,$w-2,$h-2);$b.Dispose()}
      if($state -eq 2){$b=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(55,0,0,0));$fg.FillRectangle($b,1,1,$w-2,$h-2);$b.Dispose()}
      if($state -eq 3){$b=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(120,0,0,0));$fg.FillRectangle($b,1,1,$w-2,$h-2);$b.Dispose()}
    }finally{$fg.Dispose()}
    try{$frame.Save((Join-Path $dir ("$($stem)_{0:00}.png" -f $state)),[System.Drawing.Imaging.ImageFormat]::Png)}finally{$frame.Dispose()}
   }
 }finally{$bmp.Dispose()}
 $frameCache[$cacheKey]=$stem;return $stem
}
function Write-Alias([string]$d,[string]$id,[string]$stem){
 $dir=Join-Path $root $d;$lines=@('{bitmap');for($i=0;$i -lt 4;$i++){$lines+=(' {frame "'+("$($stem)_{0:00}.png" -f $i)+'"}')};$lines+='}'
 [IO.File]::WriteAllLines((Join-Path $dir "$id.ebm"),$lines,[Text.UTF8Encoding]::new($false))
}
$sideList=@('aus','bel','bul','eng','fra','ger','ita','rus','srb','tur')
foreach($side in $sideList){foreach($b in @('inf1','inf2','empl','vehicles','tanks','doctrine')){
 $keys=@($fallback["$($side):$b"]);if($keys.Count -eq 0 -or -not $keys[0]){$keys=@($fallback[$b])};$keys=@($keys|Where-Object {$_});if($b -eq 'doctrine'){$keys=@()}
 $ids=switch($b){
   'empl' { @("empl($side)","emplacement_$side","empl_menu($side)","emplacement($side)") }
   'vehicles' { @("vehicles($side)","vehicles_menu($side)") }
   'tanks' { @("tanks($side)","tanks_menu($side)") }
   default { @("$b($side)") }
 }
 foreach($d in @('unit_icon','unit_icon_small')){$stem=New-FrameSet $d $keys $labels[$b];foreach($id in $ids){Write-Alias $d $id $stem;$categoryCount++}}
}}
"Category aliases created: $categoryCount"
foreach($row in $rows.Values){
 $id=$row.Id;$keys=@($sourceFor[$id])
 if($keys.Count -eq 0){$keys=@($fallback["$($row.Side):$($row.Button)"]);if($keys.Count -eq 0 -or -not $keys[0]){$keys=@($fallback[$row.Button])};$keys=@($keys|Where-Object {$_});$fallbackCount++}
 foreach($d in $dirs){if(Has-Icon $d $id){continue};$stem=New-FrameSet $d $keys $labels[$row.Button];Write-Alias $d $id $stem;$aliasCount++}
}
$report=[ordered]@{UniqueIds=$rows.Count;CategoryAliases=$categoryCount;CardAliases=$aliasCount;RenderedFrameSets=$frameCache.Count;FallbackIds=$fallbackCount;SourceImages=$images.Count;NoOriginalFileModified=$true}
$report|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $Lab 'icon-patch-v2\icon-validation.json') -Encoding utf8
$report|ConvertTo-Json
foreach($im in $images.Values){$im.Dispose()};$z.Dispose()


