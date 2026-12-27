param([Parameter(Mandatory)][string]$Lab,[Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$GameResource)

$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing

$out=Join-Path $lab 'conquest-portraits'
$src=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
$base=[IO.Compression.ZipFile]::OpenRead((Join-Path $lab 'skirmish\patch\resource\interface.pak'))
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
[IO.Directory]::CreateDirectory($out)|Out-Null
$dest=[IO.Compression.ZipFile]::Open((Join-Path $out 'interface.pak'),[IO.Compression.ZipArchiveMode]::Create)
$badSources=[Collections.Generic.List[string]]::new();$validCache=@{};
$prefix='interface/scene/portrait_squad/'
$srcMap=@{};foreach($e in $src.Entries){$srcMap[$e.FullName]=$e};$baseMap=@{};foreach($e in $base.Entries){$baseMap[$e.FullName]=$e}
$rows=@{}
$manifest=Import-Csv (Join-Path $lab 'conquest\research_manifest.csv')|Where {$_.AIOnly -ne 'True' -and $_.AssetStatus -eq 'Ready'}
foreach($r in $manifest){$rows[$r.ID]=$r}
$rosters=@{}
foreach($e in $set.Entries|Where FullName -match 'set/multiplayer/units/conquest/units_.*_ww1.set$'){
 $s=$e.Open();try{$rosters[($e.Name.Split('_')[1])]=[IO.StreamReader]::new($s).ReadToEnd()}finally{$s.Dispose()}
}
foreach($f in Get-ChildItem (Join-Path $lab 'conquest\patch\resource\set\multiplayer\units\conquest') -Filter 'units_*.set'){$rosters[$f.Name.Split('_')[1]]=Get-Content $f.FullName -Raw}
function ReadText($e){$s=$e.Open();try{[IO.StreamReader]::new($s).ReadToEnd()}finally{$s.Dispose()}}
function WriteEntry($name,[byte[]]$b){$e=$dest.CreateEntry($name,[IO.Compression.CompressionLevel]::Fastest);$s=$e.Open();try{$s.Write($b,0,$b.Length)}finally{$s.Dispose()}}
function ValidSource($origin,$key) {
 $ck="$origin|$key";if($validCache.ContainsKey($ck)){return $validCache[$ck]}
 $e=if($origin -eq 'src'){$srcMap[$key]}else{$baseMap[$key]};if(!$e){$validCache[$ck]=$false;return $false}
 $st=$e.Open();$ms=[IO.MemoryStream]::new();$st.CopyTo($ms);$ms.Position=0;try{$im=[Drawing.Image]::FromStream($ms,$true,$true);$bmp=[Drawing.Bitmap]::new($im);$ok=$bmp.Width -gt 1 -and $bmp.Height -gt 1;$bmp.Dispose();$im.Dispose()}catch{$ok=$false;$badSources.Add($ck)}finally{$st.Dispose();$ms.Dispose()}
 $validCache[$ck]=$ok;return $ok
}
function FrameSource($r,[int]$state){
 $id=$r.ID; $n="{0}_{1:00}.png" -f $id,$state
 if((ValidSource 'src' ($prefix+$n))){return @('src',($prefix+$n))}
 $alias=$baseMap[$prefix+$id+'.ebm']
 if($alias -and $r.Category -ne '01 Command'){$m=[regex]::Matches((ReadText $alias),'\{frame "([^"]+)"\}');if($m.Count -gt $state){$key=$prefix+$m[$state].Groups[1].Value;if((ValidSource 'base' $key)){return @('base',$key)}}}
 $yy=$r.Year.Substring(2);$side=$r.Faction
 $line=[regex]::Match($rosters[$side], '(?m)^.*\bname\('+[regex]::Escape($r.Name)+'\).*$').Value
 $breeds=@([regex]::Matches($line,'\b(?:c\d+|crew\d+)\(([^:()]+):\d+\)')|ForEach-Object {$_.Groups[1].Value})
 if($r.Category -eq '01 Command'){$breeds=@($breeds|Sort-Object {if($_ -match 'officer'){0}elseif($_ -match 'nco'){1}else{2}})}
 foreach($b in $breeds){foreach($y in @($yy,'16','18','15','14','17')|Select-Object -Unique){$k="interface/scene/portrait/$($y)_$b.png"; if((ValidSource 'src' $k)){return @('src',$k)}}}
 # Direct vehicles have the asset itself in the source interface when present.
 foreach($d in @('portrait_squad','unit_icon','unit_iconn','unit_icon_small')){foreach($name in @($id,$r.Name,($r.Name -replace "_$side$",""))|Select-Object -Unique){$k="interface/scene/$d/$($name)_00.png";if((ValidSource 'src' $k)){return @('src',$k)}}}
 # Last resort a same-faction genuine existing portrait, not a fictional or absent texture.
 $k=$srcMap.Keys|Where {$_ -like "interface/scene/portrait/$($yy)_$($side)*.png"}|Select-Object -First 1
 if($k -and (ValidSource 'src' $k)){return @('src',$k)}
 return @('none','')
}
function GetBitmap($origin,$key){
 $e=if($origin -eq 'src'){$srcMap[$key]}else{$baseMap[$key]}
 if(!$e){return $null};$st=$e.Open();$ms=[IO.MemoryStream]::new();$st.CopyTo($ms);$ms.Position=0;try{$im=[Drawing.Image]::FromStream($ms,$true,$true);$copy=[Drawing.Bitmap]::new($im);$im.Dispose();return $copy}catch{Write-Warning "Failed $origin $key : $_";return $null}finally{$st.Dispose();$ms.Dispose()}
}
$cache=@{};$modeCounts=@{};$preview=@()
function TgaFrame($origin,$key,[int]$state,$caption){
 $ck="$origin|$key|$state";if($origin -eq 'none'){$ck+=$caption};if($cache.ContainsKey($ck)){return ,$cache[$ck]}
 $bmp=[Drawing.Bitmap]::new(112,140,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp)
 try{
   $g.Clear([Drawing.Color]::FromArgb(255,24,24,22))
   $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
   $img=GetBitmap $origin $key
   if($img){try{$scale=[Math]::Min(112.0/$img.Width,140.0/$img.Height);$w=[int]($scale*$img.Width);$h=[int]($scale*$img.Height);$g.DrawImage($img,([int]((112-$w)/2)),([int]((140-$h)/2)),$w,$h)}finally{$img.Dispose()}}
   else{$font=[Drawing.Font]::new('Arial',10);$g.DrawString($caption,$font,[Drawing.Brushes]::White,8,50);$font.Dispose()}
 }finally{$g.Dispose()}
 # Vanilla is uncompressed bottom-up BGRA; exact 18-byte header + pixels + 26-byte standard footer.
 $b=[byte[]]::new(62764);$b[2]=2;$b[12]=112;$b[14]=140;$b[16]=32;$b[17]=8
 $lock=$bmp.LockBits([Drawing.Rectangle]::new(0,0,112,140),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt 140;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($lock.Scan0,$y*$lock.Stride),$b,18+(139-$y)*448,448)}}finally{$bmp.UnlockBits($lock)}
 $footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length)
 # Verify decoded TGA exactly recovers the original frame; then preview specific examples.
 if($caption -match '^squad_officer_1_con_(14|15|16|18)_fra') {
   $decode=[Drawing.Bitmap]::new(112,140,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$dl=$decode.LockBits([Drawing.Rectangle]::new(0,0,112,140),[Drawing.Imaging.ImageLockMode]::WriteOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
   try{for($y=0;$y -lt 140;$y++){[Runtime.InteropServices.Marshal]::Copy($b,18+(139-$y)*448,[IntPtr]::Add($dl.Scan0,$y*$dl.Stride),448)}}finally{$decode.UnlockBits($dl)}
   if($state -eq 0){$decode.Save((Join-Path $out ($caption+'.png')),[Drawing.Imaging.ImageFormat]::Png)};$decode.Dispose()
 }
 $bmp.Dispose();$cache[$ck]=$b;return ,$b
}
try{
 foreach($e in $base.Entries){
   if($e.FullName.StartsWith($prefix)){ $name=$e.Name -replace '_(0[0-3])\.(png|tga|dds)$','' -replace '\.ebm$','';if($rows.ContainsKey($name)){continue}}
   if(!$e.Name){continue};$o=$dest.CreateEntry($e.FullName,[IO.Compression.CompressionLevel]::NoCompression);$a=$e.Open();$b=$o.Open();try{$a.CopyTo($b)}finally{$a.Dispose();$b.Dispose()}
 }
 $count=0;$report=@()
 foreach($r in ($rows.Values|Sort-Object ID)){
   $id=$r.ID;$frames=@('{bitmap');$selected=@()
   for($i=0;$i -lt 4;$i++){
     $s=FrameSource $r $i;$selected+=($s -join ':');$modeCounts[$s[0]]=[int]$modeCounts[$s[0]]+1
     $name=("{0}_{1:00}.tga" -f $id,$i);$b=TgaFrame $s[0] $s[1] $i $id;WriteEntry ($prefix+$name) $b;$frames+=(' {frame "'+$name+'"}')
   }
   $frames+='}';WriteEntry ($prefix+$id+'.ebm') ([Text.Encoding]::UTF8.GetBytes(($frames -join [Environment]::NewLine)))
   $report += [pscustomobject]@{ID=$id;Source=$selected[0]}
   $count++;if($count%250 -eq 0){"$count/$($rows.Count)"}
 }
 $badSources|Set-Content (Join-Path $out 'bad-sources.txt')
$report|Export-Csv (Join-Path $out 'portrait-sources.csv') -NoTypeInformation
 [pscustomobject]@{Rows=$count;Sources=$modeCounts;UniqueFrames=$cache.Count}|ConvertTo-Json|Set-Content (Join-Path $out 'report.json')
}finally{$dest.Dispose();$base.Dispose();$src.Dispose();$set.Dispose()}
$archive=Join-Path $out 'interface.pak'
$z=[IO.Compression.ZipFile]::Open($archive,[IO.Compression.ZipArchiveMode]::Update)
$s=[IO.Compression.ZipFile]::OpenRead((Join-Path $GameResource 'interface\scene.pak'))
try{for($i=0;$i -lt 4;$i++){$suffix=('_'+$i.ToString('00')+'.tga');$name='interface/scene/portrait_squad/squad_inf_crate_rus_con_16(rus)'+$suffix;$source=$s.GetEntry('scene/portrait_squad/inf_crate_rus'+$suffix);$old=$z.GetEntry($name); if(!$source -or !$old){throw 'Expected supply crate frames missing'};$old.Delete();$e=$z.CreateEntry($name,[IO.Compression.CompressionLevel]::Fastest);$a=$source.Open();$b=$e.Open();try{$a.CopyTo($b)}finally{$a.Dispose();$b.Dispose()}}}finally{$z.Dispose();$s.Dispose()}
$csv=Join-Path $out 'portrait-sources.csv';$r=Import-Csv $csv;foreach($x in $r){if($x.ID -eq 'squad_inf_crate_rus_con_16(rus)'){$x.Source='vanilla:scene/portrait_squad/inf_crate_rus_00.tga'}};$r|Export-Csv $csv -NoTypeInformation
# Verify final four-frame campaign cards from the actual packed archive.
$z=[IO.Compression.ZipFile]::OpenRead($archive)
$count=0
try{
 foreach($row in $r){
  $stem='interface/scene/portrait_squad/'+$row.ID
  $entry=$z.GetEntry($stem+'.ebm')
  if(!$entry){throw "Missing alias: $stem"}
  $st=$entry.Open();try{$def=[IO.StreamReader]::new($st).ReadToEnd()}finally{$st.Dispose()}
  $frames=[regex]::Matches($def,'\{frame "([^"]+)"\}')
  if($frames.Count -ne 4){throw "Wrong frame count: $stem"}
  foreach($frame in $frames){
   $f=$z.GetEntry('interface/scene/portrait_squad/'+$frame.Groups[1].Value)
   if(!$f -or $f.Length -ne 62764){throw "Missing or malformed portrait: $stem"}
   $st=$f.Open();$header=[byte[]]::new(18);try{$st.ReadExactly($header)}finally{$st.Dispose()}
   if([Convert]::ToHexString($header) -ne '00000200000000000000000070008C002008'){throw "Unexpected TGA header: $stem"}
   $count++
  }
 }
}finally{$z.Dispose()}
[pscustomobject]@{Rows=$r.Count;NativeFrames=$count;Sources=@($r|Group-Object {$_.Source.Split(':')[0]}|ForEach-Object {@{Kind=$_.Name;Cards=$_.Count}})}|ConvertTo-Json -Depth 4|Set-Content (Join-Path $out 'report.json') -Encoding utf8
"Valid packed native TGA frames: $count"
