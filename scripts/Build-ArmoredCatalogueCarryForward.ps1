param(
 [Parameter(Mandatory)][string]$EffectiveResource,
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=[Text.UTF8Encoding]::new($false,$true)
$effective=[IO.Path]::GetFullPath($EffectiveResource).TrimEnd('\')
$native=[IO.Path]::GetFullPath($ModResource).TrimEnd('\')
$outputDir=[IO.Path]::GetFullPath($Output).TrimEnd('\')
if($outputDir -eq $effective -or $outputDir.StartsWith($effective+'\',[StringComparison]::OrdinalIgnoreCase) -or $outputDir -eq $native -or $outputDir.StartsWith($native+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Output must be isolated from both input resources'}
if(Test-Path $outputDir){if(@(Get-ChildItem -LiteralPath $outputDir -Force).Count){throw 'Use a new empty output directory'}}
$cases=@(
 @{Side='eng';From='mid';To='late';Id='rolls-royce_armored_car';Source='https://collection.awm.gov.au/C305408'},
 @{Side='ger';From='early';To='mid';Id='erhardt_e-v';Source='https://flickr.com/photos/smu_cul_digitalcollections/8589740127/in/album-72157633198636222'},
 @{Side='ger';From='early';To='late';Id='erhardt_e-v';Source='https://flickr.com/photos/smu_cul_digitalcollections/8589740127/in/album-72157633198636222'},
 @{Side='ita';From='early';To='mid';Id='lancia';Source='https://archivio.fondazioneansaldo.it/s/1/item-set/9567'},
 @{Side='ita';From='early';To='late';Id='lancia1zm';Source='https://catalog.archives.gov/id/55203676'},
 @{Side='fra';From='early';To='mid';Id='peugeot_mg_fra';Source='https://collection.awm.gov.au/C970475'},
 @{Side='fra';From='early';To='late';Id='peugeot_mg_fra';Source='https://collection.awm.gov.au/C970475'},
 @{Side='bel';From='mid';To='late';Id='lanchester_m_bel';Source='https://warcars.net/belgian-armored-cars-during-wwi/'},
 @{Side='aus';From='early';To='mid';Id='junovicz';Source='https://tanks-encyclopedia.com/ww1/austria-hungary/junovicz/'},
 @{Side='aus';From='early';To='late';Id='junovicz';Source='https://tanks-encyclopedia.com/ww1/austria-hungary/junovicz/'}
)
$year=@{early=1915;mid=1916;late=1918}
function InfRel($side,$era){"set\multiplayer\units\ww1_skirmish\$era\inf_$side.set"}
function BreedRows($t,$path){[regex]::Matches($t,'(?m)^\{"'+[regex]::Escape($path)+'"\s*\{basic\}\s*\{breed\}[^\r\n]*\}\r?$')}
function RosterRel($side,$era){"set\multiplayer\units\ww1_skirmish\$era\units_$side.set"}
function LuaRel($side,$era){"script\multiplayer\units\$side\$era.$side.lua"}
function ReadInput($rel){$p=Join-Path $effective $rel;if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing effective file $rel"};[IO.File]::ReadAllText($p,$utf8)}
function UnitBlocks($text,$id){[regex]::Matches($text,'(?ms)^\{"'+[regex]::Escape($id)+'"\s*\{charge.*?^\}\r?$')}
function LuaRows($text,$id){[regex]::Matches($text,'(?m)^[ \t]*\{[^\r\n]*\bunit\s*=\s*"'+[regex]::Escape($id)+'"[^\r\n]*\},[ \t]*\r?$')}
function NativeBreedExists($path){$rel='set/breed/'+$path+'.set';if(Test-Path -LiteralPath (Join-Path $effective ($rel -replace '/','\')) -PathType Leaf){return $true};return $null -ne $setZip.GetEntry($rel)}
function LineEnding($text){if($text.Contains("`r`n")){return "`r`n"};return "`n"}
$setZip=[IO.Compression.ZipFile]::OpenRead((Join-Path $native 'set.pak'))
$entityZip=[IO.Compression.ZipFile]::OpenRead((Join-Path $native 'entity\-WW1\Vehicles.pak'))
$updates=@{};$report=[Collections.Generic.List[object]]::new()
try{
 foreach($c in $cases){
  $s=$c.Side;$a=$c.From;$b=$c.To;$id=$c.Id;$sourceRoster=RosterRel $s $a;$targetRoster=RosterRel $s $b;$sourceLua=LuaRel $s $a;$targetLua=LuaRel $s $b
  $reason='';$crewList='';$cost='';$priceRows=0;$status='SKIP'
  try{
   $entity=@($entityZip.Entries | Where-Object {$_.FullName -match '^Vehicles/-btr/' -and $_.Name -ceq ($id+'.def')})
   if($entity.Count -ne 1){throw "Expected one exact native game entity, found $($entity.Count)"}
   $src=ReadInput $sourceRoster;$srcL=ReadInput $sourceLua
   $dst=if($updates.ContainsKey($targetRoster)){$updates[$targetRoster]}else{ReadInput $targetRoster}
   $dstL=if($updates.ContainsKey($targetLua)){$updates[$targetLua]}else{ReadInput $targetLua}
   $m=@(UnitBlocks $src $id);$lr=@(LuaRows $srcL $id)
   if($m.Count -ne 1 -or $lr.Count -ne 1){throw 'Source roster and Lua must each contain one exact ID'}
   if(@(UnitBlocks $dst $id).Count -or @(LuaRows $dstL $id).Count){throw 'Target already contains the ID'}
   $assetToken='(?i)(?:^|[\s(])'+[regex]::Escape($id)+'(?:$|[\s():])'
   foreach($cm in [regex]::Matches($dst,'\{content "([^"]+)"\}')){if([regex]::IsMatch($cm.Groups[1].Value,$assetToken)){throw 'Target already contains the same native asset via a different ID'}}
   $block=$m[0].Value.TrimEnd("`r","`n")
   if($block -notmatch '\{button "vehicles2"\}' -or $block -notmatch ('\{tags "all '+$s+' '+$a+' vehicle"\}') -or $block -notmatch '\{content "\* \( [^"]+ \)"\}'){throw 'Source entry does not meet the exact native template'}
   $costMatch=[regex]::Match($block,'\{cost (\d+)\}');if(!$costMatch.Success -or [int]$costMatch.Groups[1].Value -le 0){throw 'Invalid unchanged game cost'};$cost=$costMatch.Groups[1].Value
   $crew=[regex]::Matches($block,'mp/'+$s+'/\d{4}/[^:\s)" ]+(?=:\d+)');if(!$crew.Count){throw 'No explicit period-qualified crew in source'}
   $replacement=@{};foreach($p in $crew){$old=$p.Value;$new=[regex]::Replace($old,'(?<=/)(?:1914|1915|1916|1918)(?=/)',[string]$year[$b]);if($old -eq $new){throw 'Crew period replacement did not change'};if(!(NativeBreedExists $new)){throw "Missing exact target-period crew $new"};$replacement[$old]=$new}
   $crewList=($replacement.Values|Sort-Object -Unique)-join '; '
   $newBlock=$block.Replace('{tags "all '+$s+' '+$a+' vehicle"}','{tags "all '+$s+' '+$b+' vehicle"}')
   foreach($key in $replacement.Keys){$newBlock=$newBlock.Replace($key+':',$replacement[$key]+':')}
   $reverted=$newBlock.Replace('{tags "all '+$s+' '+$b+' vehicle"}','{tags "all '+$s+' '+$a+' vehicle"}')
   foreach($key in $replacement.Keys){$reverted=$reverted.Replace($replacement[$key]+':',$key+':')}
   if($reverted -cne $block){throw 'Unexpected change beyond period tags and exact crew path'}
   $nl=LineEnding $dst;$newBlock=$newBlock -replace '\r?\n',$nl
   $newDst=$dst+$(if($dst.EndsWith("`n")){""}else{$nl})+$newBlock+$nl
   $end=[regex]::Match($dstL,'(?m)^([ \t]*\} \}\r?\n[ \t]*\}\s*)\z');if(!$end.Success){throw 'Target Lua trailer differs from known generated catalogue structure'}
   $line=$lr[0].Value.TrimEnd("`r","`n");$newL=$dstL.Insert($end.Index,$line+(LineEnding $dstL))
   if(@(UnitBlocks $newDst $id).Count -ne 1 -or @(LuaRows $newL $id).Count -ne 1){throw 'Final exact catalogue and Lua count validation failed'}
   # Ensure every referenced exact target breed is also registered in era pricing.
   $sourceInf=InfRel $s $a; $targetInf=InfRel $s $b
   $srcInf=ReadInput $sourceInf;$dstInf=if($updates.ContainsKey($targetInf)){$updates[$targetInf]}else{ReadInput $targetInf};$newInf=$dstInf
   foreach($oldCrew in $replacement.Keys){
    $newCrew=$replacement[$oldCrew];$srcRows=@(BreedRows $srcInf $oldCrew);$targetRows=@(BreedRows $newInf $newCrew)
    if($srcRows.Count-ne1 -or $targetRows.Count-gt1){throw "Missing or ambiguous source/target breed pricing $oldCrew -> $newCrew"}
    $original=$srcRows[0].Value.TrimEnd("`r","`n")
    if($original -notmatch ('\{tags "'+$a+' '+$s+' infantry man"\}') -or $original -notmatch '\{cost [0-9.]+\}' -or $original -notmatch '\{cp [0-9.]+\}' -or $original -notmatch '\{cw [0-9.]+\}' -or $original -notmatch '\{score [0-9.]+\}'){throw "Invalid price template $oldCrew"}
    if(!$targetRows.Count){
     $pricing=$original.Replace('"'+$oldCrew+'"','"'+$newCrew+'"').Replace('{tags "'+$a+' '+$s+' infantry man"}','{tags "'+$b+' '+$s+' infantry man"}')
     if($pricing.Replace('"'+$newCrew+'"','"'+$oldCrew+'"').Replace('{tags "'+$b+' '+$s+' infantry man"}','{tags "'+$a+' '+$s+' infantry man"}')-cne$original){throw 'Unexpected price template mutation'}
     $infNl=LineEnding $newInf;$newInf=$newInf+$(if($newInf.EndsWith("`n")){''}else{$infNl})+$pricing+$infNl;$priceRows++
    }
    if(@(BreedRows $newInf $newCrew).Count-ne1){throw "Final unique target price registration failed: $newCrew"}
   }
   if($newInf-cne$dstInf){$updates[$targetInf]=$newInf};$updates[$targetRoster]=$newDst;$updates[$targetLua]=$newL;$status='ADDED';$reason='Verified native entity, exact target-period crew and unique pricing; source values and AI catalogue row unchanged'
  }catch{$reason=$_.Exception.Message}
  $report.Add([pscustomobject]@{Faction=$s;From=$a;To=$b;Id=$id;Status=$status;Cost=$cost;Crew=$crewList;AddedCrewPriceRows=$priceRows;HistoricalSource=$c.Source;Reason=$reason})
 }
}finally{$setZip.Dispose();$entityZip.Dispose()}
[IO.Directory]::CreateDirectory($outputDir)|Out-Null
foreach($rel in $updates.Keys){$file=Join-Path $outputDir ('patch\resource\'+$rel);[IO.Directory]::CreateDirectory((Split-Path $file -Parent))|Out-Null;[IO.File]::WriteAllText($file,$updates[$rel],$utf8)}
$report | Export-Csv (Join-Path $outputDir 'carry-forward-validation.csv') -NoTypeInformation -Encoding UTF8
$report | Format-Table Faction,From,To,Id,Status,Reason -AutoSize | Out-String -Width 180 | Set-Content (Join-Path $outputDir 'carry-forward-validation.txt') -Encoding UTF8
$report | Format-Table Faction,From,To,Id,Status -AutoSize
"Files changed: $($updates.Count); no source input edits, no entity assets, no installation."


