
param(
 [Parameter(Mandatory)][string]$ModResource,
 [Parameter(Mandatory)][string]$V9Resource,
 [Parameter(Mandatory)][string]$BaseSkirmishResource,
 [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Directory]::CreateDirectory($Output)|Out-Null
$entity=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity\-WW1\Vehicles.pak'))
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
$rosters='set\multiplayer\units\ww1_skirmish'
# Fictional game logistics recruitment: only five already-existing unarmed vehicles.
$models=@(
 [pscustomobject]@{Side='aus';Asset='austro-fiat';Def='Vehicles/-truck/austro-fiat/austro-fiat.def';Stem='austro_fiat';Role='Transport';Crew='aus_volunteer_moto';Years=@(1914,1916,1918);Art='austro-fiat'},
 [pscustomobject]@{Side='aus';Asset='austro-fiat_s';Def='Vehicles/-truck/austro-fiat_s/austro-fiat_s.def';Stem='austro_fiat_s';Role='Supply';Crew='aus_volunteer_moto';Years=@(1914,1916,1918);Art='austro-fiat_s'},
 [pscustomobject]@{Side='bel';Asset='berliet_s_bel';Def='Vehicles/-truck/berliet_s/berliet_s_bel.def';Stem='berliet_s_bel';Role='Supply';Crew='bel_crew_1';Years=@(1915,1916,1918);Art='berliet_s'},
 [pscustomobject]@{Side='rus';Asset='austin2-3_transport';Def='Vehicles/-truck/austin2-3_transport/austin2-3_transport.def';Stem='austin2_3_transport';Role='Transport';Crew='rus_motor_crew';Years=@(1915,1916,1917);Art='austin2-3_transport'},
 [pscustomobject]@{Side='rus';Asset='ostin2-3';Def='Vehicles/-truck/austin2-3_s/ostin2-3.def';Stem='ostin2_3';Role='Supply';Crew='rus_motor_crew';Years=@(1915,1916,1917);Art='austin2-3_transport'}
)
$utf8=[Text.UTF8Encoding]::new($false)
$report=[Collections.Generic.List[object]]::new()
function ReadEntry($e){$s=[IO.StreamReader]::new($e.Open());try{$s.ReadToEnd()}finally{$s.Dispose()}}
function WritePatch($rel,$text){
 $p=Join-Path $Output ('patch\resource\'+$rel);[IO.Directory]::CreateDirectory((Split-Path -Parent $p))|Out-Null
 [IO.File]::WriteAllText($p,$text,$utf8)
}
try{
 foreach($m in $models){
  $e=$entity.GetEntry($m.Def);if(!$e){throw "Missing exact local logistics entity: $($m.Def)"}
  $raw=ReadEntry $e
  # Supply is an already existing game asset capability, not a new mechanic.
  if(($m.Role -eq 'Supply') -ne ($raw -match '/properties/resupply\.inc')){throw "Unexpected supply role of $($m.Asset)"}
  foreach($year in $m.Years){
   $breed="set/breed/mp/$($m.Side)/$year/$($m.Crew).set";if(!$set.GetEntry($breed)){throw "Missing exact crew breed $breed"}
  }
 }
 $eras=@('early','mid','late')
 foreach($side in 'aus','bel','rus'){
  for($i=0;$i -lt $eras.Count;$i++){
   $era=$eras[$i];$items=@($models|Where Side -eq $side)
   $unitRel="$rosters\$era\units_$side.set";$infRel="$rosters\$era\inf_$side.set";$luaRel="script\multiplayer\units\$side\$era.$side.lua"
   $originalUnits=[IO.File]::ReadAllText((Join-Path $V9Resource $unitRel));$originalInf=[IO.File]::ReadAllText((Join-Path $BaseSkirmishResource $infRel));$originalLua=[IO.File]::ReadAllText((Join-Path $BaseSkirmishResource $luaRel))
   $unitText=$originalUnits;$infText=$originalInf;$luaExtra=@()
   foreach($m in $items){
    $year=$m.Years[$i];$id="squad_ww1polish_$($m.Stem)_con($side)";$crew="mp/$side/$year/$($m.Crew)"
    if($unitText.Contains('"'+$id+'"') -or $originalLua.Contains('"'+$id+'"')){throw "Already present ID $id"}
    # Explicitly register actual source crew for a phase where the original skirmish roster did not need that breed.
    $addedCrew=$false
    if(!$infText.Contains('"'+$crew+'"')){
     if($side -ne 'rus' -or $era -ne 'late' -or $crew -ne 'mp/rus/1917/rus_motor_crew'){throw "Unexpected absent crew declaration: $crew"}
     $line='{"mp/rus/1917/rus_motor_crew" {basic} {breed} {tags "late rus infantry man"} {cp 2} {cw 0.5} {cost 10} {score 0.5}}'
     $infText+=[Environment]::NewLine+$line+[Environment]::NewLine;$addedCrew=$true
    }
    $isSupply=$m.Role -eq 'Supply';$cost=if($isSupply){200}else{150};$group=if($isSupply){'supply1'}else{'wheel1'};$interval=if($isSupply){60}else{90};$tag=if($isSupply){'vehicle supply'}else{'vehicle'}
    $lines=@(
     ('{"'+$id+'"'),
     ('  {charge {delay 0} {interval '+$interval+'}}'),
     ('  {content "'+$m.Asset+' ( '+$crew+':1 )"}'),
     ('  {tags "all '+$side+' '+$era+' '+$tag+'"}'),
     ('  {group "'+$group+'"} {button "vehicles"}'),
     ('  {level 1} {cost '+$cost+'} {squad_cost_factor 1} {round_multiple 5.0}'),
     '  {cp 2} {cw 2}',
     '}'
    )
    $unitText+=[Environment]::NewLine+($lines -join [Environment]::NewLine)+[Environment]::NewLine
    $class=if($isSupply){'Class3'}else{'Class2'}
    $luaExtra+=('    { priority = 1.0, type = { "'+$class+'", "Vehicle", "Unarmed", "'+$m.Role+'" }, unit = "'+$id+'" },')
    $report.Add([pscustomobject]@{Id=$id;Side=$side;Era=$era;Year=$year;Entity=$m.Asset;Crew=$crew;Role=$m.Role;BaseMP=$cost;CP=2;Art=$m.Art;CrewDeclarationAdded=$addedCrew})
   }
   $marker=[regex]::Matches($originalLua,'(?m)^  \} \}\s*$');if($marker.Count -ne 1){throw "Unexpected Lua purchase table closing marker: $luaRel"}
   $idx=$marker[0].Index;$luaText=$originalLua.Insert($idx,($luaExtra -join [Environment]::NewLine)+[Environment]::NewLine)
   if(!$unitText.StartsWith($originalUnits,[StringComparison]::Ordinal)){throw 'Original unit configuration modified'}
   if(!$infText.StartsWith($originalInf,[StringComparison]::Ordinal)){throw 'Original crew configuration modified'}
   if($luaText.Remove($idx,($luaExtra -join [Environment]::NewLine).Length+[Environment]::NewLine.Length) -cne $originalLua){throw 'Original AI configuration modified'}
   WritePatch $unitRel $unitText;WritePatch $luaRel $luaText
   if($infText -cne $originalInf){WritePatch $infRel $infText}
  }
 }
}finally{$entity.Dispose();$set.Dispose()}
if($report.Count -ne 15){throw 'Expected 15 era-specific recruitment entries'}
$report|Export-Csv (Join-Path $Output 'logistics-manifest.csv') -NoTypeInformation -Encoding utf8
[pscustomobject]@{UniqueIds=5;EraEntries=$report.Count;CrewDeclarationsAdded=@($report|Where CrewDeclarationAdded).Count;UnchangedExistingEntries=$true;Factions=@('aus','bel','rus');OutputFiles=@(Get-ChildItem (Join-Path $Output 'patch') -Recurse -File).Count}|ConvertTo-Json|Set-Content (Join-Path $Output 'validation.json')
Get-Content (Join-Path $Output 'validation.json')
