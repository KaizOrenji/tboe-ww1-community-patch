param([Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string[]]$EffectiveResources,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=[Text.UTF8Encoding]::new($false); [IO.Directory]::CreateDirectory($Output)|Out-Null
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'));$veh=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity\-WW1\Vehicles.pak'))
function ReadEntry($e){if(!$e){throw 'Missing source entry'};$r=[IO.StreamReader]::new($e.Open());try{$r.ReadToEnd()}finally{$r.Dispose()}}
function Effective($rel){foreach($root in $EffectiveResources){$f=Join-Path $root $rel;if(Test-Path -LiteralPath $f){return [IO.File]::ReadAllText($f,$utf8)}};throw "Missing $rel"}
function WritePatch($rel,$t){$f=Join-Path $Output ('patch\resource\'+$rel);[IO.Directory]::CreateDirectory((Split-Path -Parent $f))|Out-Null;[IO.File]::WriteAllText($f,$t,$utf8)}
$rows=[Collections.Generic.List[object]]::new()
function AddRow($side,$year,$era,$kind,$actors,$asset=''){$id="squad_ww1polish_${kind}_${year}_con($side)";$content=(@($actors|%{"mp/$side/$year/$_"}) -join ' ');$role=switch($kind){medic{'Medical'};engineer{'Engineering'};wagon{'Supply'}};$art=$content;if($side -eq 'aus'){$art=$art -replace '/191[68]/','/1914/'};if($asset){$content="$asset ( $content )"};$rows.Add([pscustomobject]@{ID=$id;Faction=$side;Year=$year;Period=$era;Role=$role;Content=$content;ArtContent=$art;Asset=$asset})}
foreach($ay in @(@(1916,'mid'),@(1918,'late'))){$y=$ay[0];$e=$ay[1]; AddRow aus $y $e medic @('aus_medic:2');AddRow aus $y $e engineer @('aus_pioneer_1:1','aus_pioneer_2:1');AddRow bul $y $e medic @('bul_medic:2');AddRow bul $y $e engineer @('bul_sapper:2');AddRow tur $y $e engineer @('tur_sapper:2');AddRow bul $y $e wagon @('bul_rifle1:2') 'wagon_army_small_supply_bul';AddRow tur $y $e wagon @('tur_supply:2') 'wagon_army_small_supply_tur'}
AddRow tur 1915 early medic @('tur_medic:2');AddRow tur 1916 mid medic @('tur_medic:2')
foreach($ay in @(@(1914,'early'),@(1916,'mid'),@(1917,'late'))){AddRow rus $ay[0] $ay[1] wagon @('rus_rifle_1:2') 'wagon_army_small_supply_rus'}
$report=[Collections.Generic.List[object]]::new();$art=[Collections.Generic.List[object]]::new();$wagonArt=[Collections.Generic.List[object]]::new();$declCount=0
try{
 foreach($g in ($rows|Group-Object Faction,Period)){
  $side=$g.Group[0].Faction;$era=$g.Group[0].Period;
  $base="set\multiplayer\units\ww1_skirmish\$era";$ur="$base\units_$side.set";$ir="$base\inf_$side.set";$lr="script\multiplayer\units\$side\$era.$side.lua"
  $oldU=Effective $ur;$oldI=Effective $ir;$oldL=Effective $lr;$u=$oldU;$i=$oldI;$lua=@()
  $decl=ReadEntry ($set.GetEntry("set/multiplayer/units/conquest/inf_${side}_ww1.set"));$orig=ReadEntry ($set.GetEntry("set/multiplayer/units/conquest/units_${side}_ww1.set"))
  foreach($r in $g.Group){
   $id=$r.ID;$yr=$r.Year;$role=$r.Role;$content=$r.Content;$asset=$r.Asset
   if($u.Contains('"'+$id+'"') -or $oldL.Contains('"'+$id+'"')){throw "Duplicate ID $id"}
   # Reject a duplicate exact asset/role in this era; original templates may exist in other eras.
   if($asset -and $oldU -match ('\{content "'+[regex]::Escape($asset)+'\s')){throw "Existing asset $asset in $side/$era"}
   if(!$asset -and $oldU -match ('\{content "'+[regex]::Escape($content)+'"\}')){throw "Existing identical support team $id"}
   $actors=@([regex]::Matches($content,'(mp/[^:\s\)\("]+):(\d+)'));$sum=0;$count=0
   foreach($a in $actors){$breed=$a.Groups[1].Value;$qty=[int]$a.Groups[2].Value;$e=$set.GetEntry("set/breed/$breed.set");if(!$e){throw "Missing breed $breed"};$m=[regex]::Matches($decl,('(?m)^\{"'+[regex]::Escape($breed)+'"[^\r\n]*\bcost\((\d+)\)'));if($m.Count -ne 1){throw "Missing exact price $breed"};$cost=[int]$m[0].Groups[1].Value;$sum+=$cost*$qty;$count+=$qty
    if(!$i.Contains('"'+$breed+'"')){$cp=if($role -eq 'Medical'){3}else{2};$score=($cost*.05).ToString('0.##',[Globalization.CultureInfo]::InvariantCulture);$i+="`r`n"+('{"'+$breed+'" {basic} {breed} {tags "'+$era+' '+$side+' infantry man"} {cp '+$cp+'} {cw 0.5} {cost '+$cost+'} {score '+$score+'}}')+"`r`n";$declCount++}
    else{$m=[regex]::Matches($i,('(?m)^\{"'+[regex]::Escape($breed)+'"[^\r\n]*\{cost (\d+)\}'));if($m.Count-ne 1 -or [int]$m[0].Groups[1].Value-ne$cost){throw "Mismatched existing actor value $breed"}}
   }
   $button='inf2';$baseMP=0;$cw=0;$cp=0;$interval=60;$tag='infantry engineer builder';$group='single_eng';$ai='"Class3", "Infantry", "Team"'
   if($role -eq 'Medical'){$tag='infantry medic';$group='single_medic';$interval=0}
   if($role -eq 'Supply'){$e=$veh.GetEntry("Vehicles/-generic/-cart/wagon_army_small_supply/$asset.def");if(!(ReadEntry $e).Contains('resupply')){throw "Not existing supply wagon $asset"};$button='vehicles';$baseMP=500;$cw=2;$cp=4;$tag='vehicle supply';$group='supply1';$ai='"Class3", "Vehicle", "Unarmed", "Supply"';$wagonArt.Add([pscustomobject]@{Id=$id;Side=$side;Entity=$asset;Art='wagon_army_small_supply';Role=$role})}
   else{$art.Add([pscustomobject]@{Id=$id;Side=$side;Year=$yr;Content=$r.ArtContent})}
   $lines=@(('{'+'"'+$id+'"'),('  {charge {delay 0} {interval '+$interval+'}}'),('  {content "'+$content+'"}'),('  {tags "all '+$side+' '+$era+' '+$tag+'"}'),('  {group "'+$group+'"} {button "'+$button+'"}'),('  {level 1} {cost '+$baseMP+'} {squad_cost_factor 1} {round_multiple 5.0}'));if($asset){$lines+=('  {cp '+$cp+'} {cw '+$cw+'}')};$lines+='}';$u+="`r`n"+($lines -join "`r`n")+"`r`n";$lua+=('    { priority = 1.0, type = { '+$ai+' }, unit = "'+$id+'" },')
   $report.Add([pscustomobject]@{ID=$id;Faction=$side;Year=$yr;Period=$era;Role=$role;Content=$content;Asset=$asset;ActorCount=$count;BaseCost=$sum;FixedCost=$baseMP;Button=$button;Group=$group;CP=$cp;CW=$cw})
  }
  $m=[regex]::Matches($oldL,'(?m)^  \} \}\s*$');if($m.Count-ne 1){throw "AI closing marker $lr"};$extra=($lua -join "`r`n")+"`r`n";$idx=$m[0].Index;$l=$oldL.Insert($idx,$extra);if(!$u.StartsWith($oldU,[StringComparison]::Ordinal)-or !$i.StartsWith($oldI,[StringComparison]::Ordinal)-or $l.Remove($idx,$extra.Length)-cne$oldL){throw 'Existing content modified'};WritePatch $ur $u;WritePatch $lr $l;if($i-cne$oldI){WritePatch $ir $i}
 }
}finally{$set.Dispose();$veh.Dispose()}
$report|Export-Csv (Join-Path $Output 'manifest.csv') -NoTypeInformation -Encoding utf8;$art|Export-Csv (Join-Path $Output 'character-art-manifest.csv') -NoTypeInformation -Encoding utf8;$wagonArt|Export-Csv (Join-Path $Output 'wagon-art-manifest.csv') -NoTypeInformation -Encoding utf8
[pscustomobject]@{IDs=$report.Count;MedicalOrEngineering=$art.Count;SupplyWagons=$wagonArt.Count;AddedDeclarations=$declCount;UnchangedExistingEntries=$true;OutputFiles=@(Get-ChildItem (Join-Path $Output 'patch') -Recurse -File).Count}|ConvertTo-Json|Set-Content (Join-Path $Output 'validation.json');Get-Content (Join-Path $Output 'validation.json')
