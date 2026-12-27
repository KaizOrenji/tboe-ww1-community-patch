
param(
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$BaseSkirmishResource,
 [Parameter(Mandatory)][string]$V9Resource,
 [Parameter(Mandatory)][string]$V10Resource,
 [Parameter(Mandatory)][string]$ConquestV11Resource,
 [Parameter(Mandatory)][string]$Manifest,
 [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Directory]::CreateDirectory($Output)|Out-Null
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
$rosters='set\multiplayer\units\ww1_skirmish'
$utf8=[Text.UTF8Encoding]::new($false)
$rows=@(Import-Csv $Manifest)
if(!$rows.Count){throw 'Empty V11 Conquest character manifest'}
function ReadEntry($e){if(!$e){throw 'Missing source archive entry'};$s=[IO.StreamReader]::new($e.Open());try{$s.ReadToEnd()}finally{$s.Dispose()}}
function GetEffective($relative){
 foreach($root in @($V10Resource,$V9Resource,$BaseSkirmishResource)){
  $p=Join-Path $root $relative;if(Test-Path -LiteralPath $p){return [IO.File]::ReadAllText($p,$utf8)}
 }
 throw "Missing effective base Skirmish file $relative"
}
function GetConquestInf([string]$side){
 $relative="set/multiplayer/units/conquest/inf_$($side)_ww1.set"
 $p=Join-Path $ConquestV11Resource ($relative.Replace('/','\'))
 if(Test-Path -LiteralPath $p){return [IO.File]::ReadAllText($p,$utf8)}
 return (ReadEntry ($set.GetEntry($relative)))
}
function WritePatch($relative,$text){
 $p=Join-Path $Output ('patch\resource\'+$relative);[IO.Directory]::CreateDirectory((Split-Path -Parent $p))|Out-Null;[IO.File]::WriteAllText($p,$text,$utf8)
}
# Preserve canonical Conquest years for labels and art; in overlapping early Skirmish period, avoid identical formations with identical actor costs.
$active=[Collections.Generic.List[object]]::new()
$skipped=[Collections.Generic.List[object]]::new()
foreach($g in ($rows|Group-Object -Property Faction,Period,@{E={$_.ID -replace '_191[4-8]_con','_YEAR_con'}})){
 $variants=@($g.Group|Sort-Object @{E={[int]$_.Year};Descending=$true})
 $seen=@{}
 foreach($r in $variants){
  $signature=($r.Content -replace '/191[4-8]/','/YEAR/')+'|'+$r.BaseCost+'|'+$r.ActorCount+'|'+$r.Role
  if($seen.ContainsKey($signature)){$skipped.Add([pscustomobject]@{ID=$r.ID;EquivalentActiveID=$seen[$signature];Reason='Same formation, actor roster and total price in overlapping era; latest year used in Skirmish'});continue}
  $seen[$signature]=$r.ID;$active.Add($r)
 }
}
$report=[Collections.Generic.List[object]]::new();$crewReport=[Collections.Generic.List[object]]::new()
$artRows=[Collections.Generic.List[object]]::new()
try{
 # All shared Conquest IDs get native art, including any equivalent early IDs intentionally only available in Conquest.
 foreach($r in $rows){$artRows.Add([pscustomobject]@{Id=$r.ID;Side=$r.Faction;Year=[int]$r.Year;Content=$r.Content})}
 foreach($g in ($active|Group-Object Faction,Period)){
  $side=$g.Group[0].Faction;$era=$g.Group[0].Period
  if($side -notin @('aus','bel','bul','eng','fra','ger','ita','rus','srb','tur') -or $era -notin @('early','mid','late')){throw "Unknown faction/period $side $era"}
  $unitRel="$rosters\$era\units_$side.set";$infRel="$rosters\$era\inf_$side.set";$luaRel="script\multiplayer\units\$side\$era.$side.lua"
  $oldUnits=GetEffective $unitRel;$oldInf=GetEffective $infRel;$oldLua=GetEffective $luaRel
  $unitText=$oldUnits;$infText=$oldInf;$luaExtra=@();$decl=GetConquestInf $side
  foreach($r in ($g.Group|Sort-Object ID)){
   $id=$r.ID;$year=[int]$r.Year
   if($unitText.Contains('"'+$id+'"') -or $oldLua.Contains('"'+$id+'"')){throw "Existing ID $id"}
   if([regex]::Matches($oldUnits,'(?m)\{content "([^"]+)"\}')|Where {$_.Groups[1].Value -ceq $r.Content}){throw "Duplicate original exact composition $id"}
   $members=@([regex]::Matches($r.Content,'(mp/[^:\s\)\("]+):(\d+)'))
   if(!$members.Count){throw "No exact character members $id"}
   $costSum=0;$actorCount=0
   foreach($m in $members){
    $breed=$m.Groups[1].Value;$qty=[int]$m.Groups[2].Value;$actorCount+=$qty
    if($breed -notlike "mp/$side/$year/*" -or !$set.GetEntry("set/breed/$breed.set")){throw "Invalid exact source character $breed"}
    $match=[regex]::Matches($decl,('(?m)^\{"'+[regex]::Escape($breed)+'"[^\r\n]*\bcost\((\d+)\)[^\r\n]*$'))
    if($match.Count -ne 1){throw "Expected exact effective source cost declaration $breed"}
    $cost=[int]$match[0].Groups[1].Value;if($cost -le 0){throw "Invalid source actor cost $breed"}
    $costSum+=$cost*$qty
    if(!$infText.Contains('"'+$breed+'"')){
     $score=($cost*.05).ToString('0.##',[Globalization.CultureInfo]::InvariantCulture)
     $line='{"'+$breed+'" {basic} {breed} {tags "'+$era+' '+$side+' infantry man"} {cp 2} {cw 0.5} {cost '+$cost+'} {score '+$score+'}}'
     $infText+=[Environment]::NewLine+$line+[Environment]::NewLine
     $crewReport.Add([pscustomobject]@{Faction=$side;Era=$era;Breed=$breed;Cost=$cost})
    }else{
     $existing=[regex]::Matches($infText,('(?m)^\{"'+[regex]::Escape($breed)+'"[^\r\n]*\{cost (\d+)\}[^\r\n]*$'))
     if($existing.Count -ne 1 -or [int]$existing[0].Groups[1].Value -ne $cost){throw "Existing actor declaration differs in $breed"}
    }
   }
   if($actorCount -ne [int]$r.ActorCount -or $costSum -ne [int]$r.BaseCost){throw "Conquest and Skirmish actor cost/quantity differ: $id"}
   $button='inf1';$group='squad_2';$delay=0;$interval=60;$tag='infantry';$ai='"Class2", "Infantry", "Squad"';$doc=$true
   if($r.Role -eq 'Engineering'){$button='inf2';$group='single_eng';$interval=60;$tag='infantry engineer builder';$ai='"Class3", "Infantry", "Team"';$doc=$false}
   elseif($r.Role -eq 'Medical'){$button='inf2';$group='single_medic';$interval=0;$tag='infantry medic';$ai='"Class3", "Infantry", "Team"';$doc=$false}
   elseif($id -match 'foreign_legion'){$button='inf1c'}
   elseif($id -match 'arditi'){$button='inf1b';$group='squad_3';$delay=180;$interval=180}
   elseif($id -match 'cossacks'){$button='inf1'}
   else{throw "Unknown shared character group $id"}
   # V9 infantry convention: individual actors supply the purchase price, not a second summed fixed base charge.
   # The same established native group controls collective cooldowns and tags; new units introduce no new functionality.
   $lines=@(
    ('{"'+$id+'"'),
    ('  {charge {delay '+$delay+'} {interval '+$interval+'}}'),
    ('  {content "'+$r.Content+'"}'),
    ('  {tags "all '+$side+' '+$era+' '+$tag+'"}'),
    ('  {group "'+$group+'"} {button "'+$button+'"}'),
    '  {level 1} {cost 0} {squad_cost_factor 1} {round_multiple 5.0}'
   )
   if($doc){$lines+=('  {doctrine '+$era+'_'+$side+'_allround}')}
   $lines+='}'
   $unitText+=[Environment]::NewLine+($lines -join [Environment]::NewLine)+[Environment]::NewLine
   $luaExtra+=('    { priority = 1.0, type = { '+$ai+' }, unit = "'+$id+'" },')
   $report.Add([pscustomobject]@{Id=$id;Side=$side;Era=$era;Year=$year;Content=$r.Content;ActorCount=$actorCount;ActorCostTotal=$costSum;Button=$button;Group=$group;Role=$r.Role})
  }
  $marker=[regex]::Matches($oldLua,'(?m)^  \} \}\s*$');if($marker.Count -ne 1){throw "Unexpected AI list closure $luaRel"}
  $idx=$marker[0].Index;$added=($luaExtra -join [Environment]::NewLine)+[Environment]::NewLine;$luaText=$oldLua.Insert($idx,$added)
  if(!$unitText.StartsWith($oldUnits,[StringComparison]::Ordinal) -or !$infText.StartsWith($oldInf,[StringComparison]::Ordinal) -or $luaText.Remove($idx,$added.Length) -cne $oldLua){throw "Existing roster/AI content modified $side/$era"}
  WritePatch $unitRel $unitText;WritePatch $luaRel $luaText
  if($infText -cne $oldInf){WritePatch $infRel $infText}
 }
}finally{$set.Dispose()}
$report|Export-Csv (Join-Path $Output 'character-roster-manifest.csv') -NoTypeInformation -Encoding utf8
$artRows|Export-Csv (Join-Path $Output 'character-art-manifest.csv') -NoTypeInformation -Encoding utf8
$crewReport|Export-Csv (Join-Path $Output 'new-character-declarations.csv') -NoTypeInformation -Encoding utf8
$skipped|Export-Csv (Join-Path $Output 'equivalent-early-variants.csv') -NoTypeInformation -Encoding utf8
[pscustomobject]@{SharedConquestIds=$rows.Count;SkirmishPurchaseIds=$report.Count;EquivalentEarlyVariantsNotDuplicated=$skipped.Count;NewActorDeclarations=$crewReport.Count;OutputFiles=@(Get-ChildItem (Join-Path $Output 'patch') -Recurse -File).Count;UnchangedExistingEntries=$true}|ConvertTo-Json|Set-Content (Join-Path $Output 'validation.json')
Get-Content (Join-Path $Output 'validation.json')
