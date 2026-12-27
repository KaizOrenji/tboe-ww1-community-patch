param(
 [Parameter(Mandatory)][string]$SourcePak,
 [Parameter(Mandatory)][string]$Output, [Parameter(Mandatory)][string]$BaseResource,
 [switch]$AuditOnly
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z=[IO.Compression.ZipFile]::OpenRead($SourcePak)
$encoding=[Text.UTF8Encoding]::new($false)
function Read-Z([string]$n) {
 $e=$z.GetEntry($n); if(!$e){throw "Missing $n"}
 $s=[IO.StreamReader]::new($e.Open()); try{$s.ReadToEnd()}finally{$s.Dispose()}
}
function Save([string]$relative,[string]$contents) {
 if($AuditOnly){return}
 $path=Join-Path $Output $relative
 [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
 [IO.File]::WriteAllText($path,$contents,$encoding)
}
function Arg([string]$s,[string]$key,[string]$default='') {
 $m=[regex]::Match($s,'(?<!\w)'+[regex]::Escape($key)+'\(([^)\r\n]+)\)')
 if($m.Success){$m.Groups[1].Value.Trim()}else{$default}
}
function Get-Category([string]$name,[string]$macro,[string]$source,[bool]$direct) {
 $n=$name.ToLowerInvariant()
 $b=Arg $source 'b'
 if($n -match 'officer|(^|_)hq($|_)|command|headquarter'){return '01 Command'}
 if($direct -and ($b -eq 'tanks' -or $n -match 'little_willie|(^|_)mark[_-]|(^|_)mk[_-]?[ivx0-9]|(^|_)mk_a|(^|_)mk_b|a7v|renault.ft|chamond|schneider$|char_2c|fiat2000|(^|_)ft17|armou?red_car|putilov|austin|lanchester|(^|_)lancia')){return '09 Armour'}
 if($n -match 'bleriot|taube|sopwith|nieuport|breguet|spad|albatros|fokker|zeppelin|plane|aviation|aircraft|c32_con'){return '10 Aviation'}
 if($n -match 'medic|sanitar|corpsman|hospital|ambulance'){return '03 Medical'}
 if($n -match 'engineer|sapper|pionier|miner|repair|entrench|construction|bridge'){return '04 Engineering'}
 if($n -match 'sniper|sharpshooter|recon|scout|observer|periscope|spotter'){return '05 Reconnaissance'}
 if($n -match 'cavalry|cavaler|[ck]urass|ulanen|uhlan|hussar|hussard|dragoon|cossack|cossac|eskadron|mounted|(^|_)cav(_|$)' -or $macro -match 'cavalry'){return '06 Cavalry'}
 if($n -match 'supply|ammo|(^|_)crate|limber|caisson|wagon|transport|horse_wild|horse_double|(^|_)cart|mule|berliet|opel1912|renaultag|wanderer|cavalry_train|dodge_model|(^|_)fiat15|truck'){return '07 Logistics'}
 if($n -match '(^|_)mg\d|machinegun|vickers|vicker|hotchkiss|maxim|lewis|mle1907|browning|revelli|m1895|m1917|flamer|mortar|mortier|min(en)?werfer|granatenwerfer|anti_tank|(^|_)at(_|$)' -and ($direct -or $n -match 'crew|squad_303|squad_mg|squad_maxim|squad_hotchkiss|squad_lewis|squad_vick|squad_mle1907|squad_fra_hotchkiss|squad_mortar')){return '08 Support'}
 if($direct -or $macro -match 'supply_cannon') {
  if($n -match 'cannon|canon|canone|cannone|canoni|obice|howitzer|(^|_)how($|_)|lefh|morser|(^|_)\d+mm|(^|_)\d+cm|(^|_)bl60|(^|_)k\d+|artillery|schneider|skoda|gun_carrier'){return '08 Support'}
  return '07 Logistics'
 }
 return '02 Infantry'
}
function Family-Info([string]$id,[int]$year) {
 $name=($id -replace '\([^)]+\)$','').ToLowerInvariant()
 $name=$name -replace '^(191[4-8])_',''
 $name=$name -replace '_191[4-8](?=_|$)',''
 $name=$name -replace '_con_(14|15|16|17|18)(?=_|$)',''
 if($name -match ('_'+($year%100)+'(_[a-z]{3})?$')) {$name=$name -replace ('_'+($year%100)+'(?=_[a-z]{3}$|$)'),' '}
 $name=$name.Trim().Replace(' ','')
 $name=$name -replace '_con(?:quest)?(?=_|$)',''
 $name=$name -replace '_(aus|bel|bul|eng|fra|ger|ita|rus|srb|tur|usa)$',''
 $variant=1
 if($id -match '(?i)_(\d{1,2})_con_(?:14|15|16|17|18)(?:_[a-z]+)?(?:\([^)]+\))?$') {
  $variant=[int]$Matches[1]; $name=$name -replace ('_'+$variant+'$'),''
 } elseif($id -match '(?i)_(\d{1,2})_con(?:quest)?(?:\([^)]+\))?$'){
  $variant=[int]$Matches[1]; $name=$name -replace ('_'+$variant+'$'),''
 }
 [pscustomobject]@{Family=$name;Variant=$variant}
}
$settings=Read-Z 'set/multiplayer/units/conquest/settings.set'
$macroDefs=@{}
$defMatches=[regex]::Matches($settings,'(?m)^[ \t]*\(define\s+"([^"\r\n]+)"')
for($i=0;$i -lt $defMatches.Count;$i++){
 $s=$defMatches[$i]; $end=if($i+1 -lt $defMatches.Count){$defMatches[$i+1].Index}else{$settings.Length}
 $macroDefs[$s.Groups[1].Value]=$settings.Substring($s.Index,$end-$s.Index)
}
$roster=Read-Z 'set/multiplayer/units/roster_conquest.set'
$factions=@([regex]::Matches($roster,'\(include\s+"conquest/units_([a-z]+)_ww1\.set"\)')|ForEach-Object {$_.Groups[1].Value})
if($factions.Count -ne 11){throw "Expected eleven installed roster factions, found $($factions.Count)"}
$manifest=[System.Collections.Generic.List[object]]::new()
$excluded=[System.Collections.Generic.List[object]]::new()
$fixes=[System.Collections.Generic.List[object]]::new()
$breeds=@{};foreach($e in $z.Entries){if($e.FullName -match '^set/breed/'){$breeds[$e.FullName]=$true}}
$entityIds=@{}
$modResource=Split-Path -Parent $SourcePak

foreach($root in @($modResource,$baseResource)){
 foreach($file in @(Get-ChildItem (Join-Path $root 'entity') -Recurse -File -Filter '*.pak' -ErrorAction SilentlyContinue)+@(Get-ChildItem $root -File -Filter 'entity*.pak' -ErrorAction SilentlyContinue)){
  $zz=[IO.Compression.ZipFile]::OpenRead($file.FullName)
  try{foreach($e in $zz.Entries){if($e.FullName -match '\.def$'){$entityIds[[IO.Path]::GetFileNameWithoutExtension($e.FullName)]=$true}}}finally{$zz.Dispose()}
 }
 Get-ChildItem (Join-Path $root 'entity') -Recurse -File -Filter '*.def' -ErrorAction SilentlyContinue|ForEach-Object {$entityIds[$_.BaseName]=$true}
}
if($entityIds.Count -lt 1000){throw 'Entity index incomplete'}
$breedAdds=[System.Collections.Generic.List[object]]::new()
function BreedRole([string]$n) {
 if($n -match 'nco|sergeant|sgt|cpl|jemadar'){return 'nco'}
 if($n -match 'officer|lt$|cpt$'){return 'officer'}
 if($n -match 'sniper|sharpshooter'){return 'sniper'}
 if($n -match 'flam(er)?$'){return 'flamer'}
 if($n -match 'mg|chauchat|lewis|vickers|gunner'){return 'mg'}
 if($n -match 'sapper|engineer'){return 'engineer'}
 if($n -match 'medic|corpsman'){return 'medic'}
 if($n -match 'artillery|art_crew'){return 'artillery'}
 if($n -match 'cyclist|hussar|cavalry'){return 'cavalry'}
 if($n -match 'pilot|aircrew'){return 'pilot'}
 return 'rifle'
}
function PrefixMatch([string]$a,[string]$b){
 $aa=$a -split '_';$bb=$b -split '_';$n=0
 for($i=0;$i -lt [Math]::Min($aa.Count,$bb.Count);$i++){if($aa[$i] -ne $bb[$i]){break};$n++}
 $n
}
$duplicates=[System.Collections.Generic.List[object]]::new()
$reports=[System.Collections.Generic.List[object]]::new()
$techNames=@('reinforcement_stage_2','reinforcement_stage_3','reinforcement_stage_4','reinforcement_stage_5','defense_level_1','defense_level_2','defense_level_3')
try {
foreach($f in $factions){
 $rel="set/multiplayer/units/conquest/units_$($f)_ww1.set"
 $raw=Read-Z $rel
 $original=$raw
 # Corrections restricted to aliases verified in installed faction archive; preserve squad IDs.
 if($f -eq 'bel'){
  if(!$entityIds.ContainsKey('75mm_shneider_how')){throw 'Belgian exact generic vehicle unavailable'}
  $raw=$raw -replace 'vehicle\(75mm_shneider_how_bel\)','vehicle(75mm_shneider_how)'
  # Direct AI record uses the same generic entity as the faction's existing convoy; preserve ID and stats.
  $raw=[regex]::Replace($raw,'(?s)(\{"75mm_shneider_how_bel"\s*)\("vehicle3"(?=[^}]*?\bside\(bel\))',{param($m) $m.Groups[1].Value+'("squad_vehicle3" vehicle(75mm_shneider_how)'})
 }
 if($f -eq 'fra'){
  $raw=$raw -replace '(?<=\()(fra_(?:hussar_|chasseurs_a_pied_)?)(ciclistes)(?=:)','$1cyclistes'
  $raw=$raw -replace '(?<=\()fra_crurassier_(1|2|nco)(?=:)', 'fra_curassier_$1'
 }
 if($f -eq 'eng'){
  # Extra unused argument of the 3-type template; remove nonexistent breed reference.
  $raw=[regex]::Replace($raw,'(?m)^[^\r\n]*\bname\(squad_royal_irish_reg_3_con_14\)[^\r\n]*$',{param($m) $m.Value -replace '\s+c4\(irish_mg:1\)',''})
 }
 if($f -eq 'srb'){
  $raw=[regex]::Replace($raw,'(?m)^[^\r\n]*\bname\(squad_75mm_shneider_shield_how_convoy_[12]_srb\)[^\r\n]*c1\(serb_artilleryman:1\)[^\r\n]*$',{param($m) $m.Value.Replace('c1(serb_artilleryman:1)','c1(serb_artillery_l_ban:1)')})
 }
 if($f -eq 'ger'){
  $raw=$raw -replace 'den_rifle1::3','den_rifle1:3' -replace 'den_nco::1','den_nco:1'
 }
 if($f -eq 'tur'){
  $raw=[regex]::Replace($raw,'(?m)^[ \t]*\("squad_with3types_conquest"[^\r\n]*\bname\(squad_hejaz_expeditionary_brigade_1_con_15\)[^\r\n]*c2\(tur_hejaz_officer:1\)\)[ \t]*\r?$',{param($m) $m.Value.Replace('squad_with3types_conquest','squad_with2types_conquest')})
 }
 if($raw -cne $original){
  Save "patch/resource/$rel" $raw
  $fixes.Add([pscustomobject]@{Faction=$f;Source=$rel;Reason='Verified existing breed aliases / malformed or unused template parameters'})
 }
 $clean=($raw -replace '(?im)^[ \t]*;[/ \t]*(?:ai|bots)(?:\s*only)?[ \t]*\r?$','__WW1_AI_ONLY__') -replace '(?m);[^\r\n]*',''
 $aiMarker=$clean.IndexOf('__WW1_AI_ONLY__')
 $infRelative="set/multiplayer/units/conquest/inf_$($f)_ww1.set"
 $infRaw=Read-Z $infRelative
 $infRows=[System.Collections.Generic.List[object]]::new()
 $declared=@{}
 foreach($irow in [regex]::Matches($infRaw,'(?m)^[ \t]*\{"(mp/([^/]+)/(\d{4})/([^"\r\n]+))"[^\r\n]*\}')){
  $path=$irow.Groups[1].Value
  $declared[$path]=$true
  $infRows.Add([pscustomobject]@{Path=$path;Side=$irow.Groups[2].Value;Year=[int]$irow.Groups[3].Value;Name=$irow.Groups[4].Value;Line=$irow.Value;Role=(BreedRole $irow.Groups[4].Value)})
 }
 $infAppend=[System.Collections.Generic.List[string]]::new()
 $entryRegex='(?m)^[ \t]*(?:\{"(?<direct>[^"\r\n]+)"|\("(?<macro>[^"\r\n]+)"[^\r\n]*?\bname\((?<name>[^)\r\n]+)\))'
 $entries=[regex]::Matches($clean,$entryRegex)
 $rows=[System.Collections.Generic.List[object]]::new()
 for($k=0;$k -lt $entries.Count;$k++){
  $m=$entries[$k]
  $end=if($k+1 -lt $entries.Count){$entries[$k+1].Index}else{$clean.Length}
  $body=$clean.Substring($m.Index,$end-$m.Index).Trim()
  $isDirect=$m.Groups['direct'].Success
  $name=if($isDirect){$m.Groups['direct'].Value}else{$m.Groups['name'].Value}
  $macro=if($isDirect){[regex]::Match($body,'\("([^"]+)"').Groups[1].Value}else{$m.Groups['macro'].Value}
  $side=Arg $body 'side' $f
  $period=Arg $body 'period'
  if(!$period -or $period -notmatch '^\d{4}$'){throw "Period missing in $f $name"}
  [int]$year=$period
  [int]$min=Arg $body 'min_stage' '0'
  [int]$max=Arg $body 'max_stage' '99'
  if($max -lt $min){throw "Invalid research range $f $name"}
  if(!$macroDefs.ContainsKey($macro)){throw "Unknown unit macro $macro in $f $name"}
  if(!$isDirect -and $macroDefs[$macro] -notmatch '\{"%name\(%side\)"'){throw "Unexpected named macro pattern $macro"}
  $id=if($isDirect){$name}else{"$name($side)"}
  $cat=Get-Category $name $macro $body $isDirect
  $fam=Family-Info $id $year
  $required=@([regex]::Matches($macroDefs[$macro],'%(c\d+|crew\d*|vehicle\d*)(?!\w)')|ForEach-Object {$_.Groups[1].Value}|Sort-Object -Unique)
  $missingArgs=@($required|Where-Object {$body -notmatch ('(?<!\w)'+$_+'\(')})
  $missingBreeds=@();$missingDeclarations=@()
  foreach($a in [regex]::Matches($body,'(?<!\w)(?:c\d+|crew\d*)\(([^)\r\n]+)\)')){
   $v=$a.Groups[1].Value -split ':'
   if($v[-1] -eq '0'){continue}
   $asset="set/breed/mp/$side/$year/$($v[0]).set"
   if(!$breeds.ContainsKey($asset)){$missingBreeds+=$asset;continue}
   $decl="mp/$side/$year/$($v[0])"
   if(!$declared.ContainsKey($decl) -and $f -ne 'usa'){
    $wanted=$v[0]
    $role=BreedRole $wanted
    # Prefer exact same name in another era; otherwise equivalent role in the same era and faction.
    $candidate=@($infRows|Where-Object {$_.Side -eq $side -and ($_.Name -eq $wanted -or ($_.Year -eq $year -and $_.Role -eq $role))}|Sort-Object @{E={if($_.Name -eq $wanted){0}else{1}}},@{E={if($_.Year -eq $year){0}else{1}}},@{E={-(PrefixMatch $wanted $_.Name)}},Name)
    if($candidate.Count -eq 0 -and $decl -eq 'mp/tur/1918/tur_yildirim_flam'){
     # Same 1918 tier-3 specialist template already used by another WW1 faction.
     $fallbackPath='mp/aus/1918/aus_jagdkommandos_flam'
     $fallback=[regex]::Match((Read-Z 'set/multiplayer/units/conquest/inf_aus_ww1.set'),'(?m)^[ \t]*\{"'+[regex]::Escape($fallbackPath)+'"[^\r\n]*\}')
     if($fallback.Success){$candidate=@([pscustomobject]@{Path=$fallbackPath;Side='aus';Year=1918;Name='aus_jagdkommandos_flam';Line=$fallback.Value;Role='flamer'})}
    }
    if($candidate.Count -eq 0){$missingDeclarations+=$decl;continue}
    $template=$candidate[0]
    $line=$template.Line.Replace('{"'+$template.Path+'"','{"'+$decl+'"')
    if($template.Side -ne $side){$line=$line.Replace("side($($template.Side))","side($side)")}
    if($template.Year -ne $year){
     $line=$line.Replace("period($($template.Year))","period($year)")
     $sameEra=@($infRows|Where-Object {$_.Side -eq $side -and $_.Year -eq $year}|Select-Object -First 1)
     if($sameEra.Count -eq 0){$missingDeclarations+=$decl;continue}
     foreach($key in @('r','rm')){
      $oldValue=Arg $line $key
      $newValue=Arg $sameEra[0].Line $key
      if($oldValue -and $newValue){$line=$line -replace ('(?<!\w)'+$key+'\('+[regex]::Escape($oldValue)+'\)'),($key+'('+$newValue+')')}
     }
    }
    $declared[$decl]=$true
    $infAppend.Add($line)
    $breedAdds.Add([pscustomobject]@{Faction=$f;Path=$decl;Template=$template.Path;Role=$role;OriginalLine=$template.Line;NewLine=$line})
   }
  }
  $vehicleIds=@([regex]::Matches($body,'(?<!\w)vehicle\d*\(([^)\r\n]+)\)')|ForEach-Object {$_.Groups[1].Value})
  if($isDirect -and $macro -match '^(vehicle\d*|emplacement)$'){$vehicleIds+=$name}
  $missingVehicles=@($vehicleIds|Where-Object {!$entityIds.ContainsKey($_)})
  $isAI=($aiMarker -ge 0 -and $m.Index -gt $aiMarker)
  $assetStatus=if($f -eq 'usa'){'Disabled: USA WW1 crew assets absent'}elseif($missingArgs.Count -or $missingBreeds.Count -or $missingDeclarations.Count -or $missingVehicles.Count){'Excluded: invalid roster content'}elseif($isAI){'AI-only'}else{'Ready'}
  if($assetStatus -notin @('Ready','AI-only')){$excluded.Add([pscustomobject]@{Faction=$f;ID=$id;Name=$name;Year=$year;Source=$rel;Category=$cat;AssetStatus=$assetStatus;MissingArgs=($missingArgs -join ' ');MissingBreeds=(($missingBreeds|Sort-Object -Unique) -join ' ');MissingDeclarations=($missingDeclarations -join ' ');MissingVehicles=($missingVehicles -join ' ')})}
  $rows.Add([pscustomobject]@{Faction=$f;ID=$id;Name=$name;Macro=$macro;Side=$side;Year=$year;MinStage=$min;MaxStage=$max;Category=$cat;Family=$fam.Family;Variant=$fam.Variant;Kind=if($isDirect){'direct'}else{'named macro'};Order=$k;Source=$rel;Occurrences=1;AssetStatus=$assetStatus;MissingBreeds=($missingBreeds -join ' ');MissingArgs=($missingArgs -join ' ');MissingDeclarations=($missingDeclarations -join ' ');MissingVehicles=($missingVehicles -join ' ');AIOnly=$isAI;X=-1;Y=-1;Cost=0;Requires=@()})
 }
 if($infAppend.Count -gt 0){
  Save "patch/resource/$infRelative" ($infRaw.TrimEnd()+[Environment]::NewLine+'; WW1 Polish: exact existing assets, pricing from corresponding original role.'+[Environment]::NewLine+($infAppend -join [Environment]::NewLine)+[Environment]::NewLine)
 }
 $units=@($rows|Group-Object ID|ForEach-Object{
  $group=$_.Group
  $best=@($group|Sort-Object @{E={if($_.AssetStatus -eq 'Ready'){0}else{1}}},Year,MinStage,Order)[0]
  $best.Occurrences=$group.Count
  if($group.Count -gt 1){$duplicates.Add([pscustomobject]@{Faction=$f;ID=$best.ID;Occurrences=$group.Count;Years=($group.Year -join ',');Source=$rel})}
  $best
 })
 # Candidate manifest includes unavailable IDs while actual tree includes valid nodes only.
 $allUnits=@($units)
 $units=@($units|Where-Object AssetStatus -eq 'Ready')
 if($f -eq 'usa'){
  $lines=@(
   '{IconGap 28}',
   '; USA unavailable in this beta: WW1 1917/18 breed assets are absent.',
   '{ tech "defense_level_1" requires "reinforcement_stage_2" costs 1 position 2 0}',
   '{ tech "defense_level_2" requires "reinforcement_stage_3 defense_level_1" costs 5 position 4 0}',
   '{ tech "defense_level_3" requires "reinforcement_stage_4 defense_level_2" costs 7 position 6 0}',
   '{ tech "reinforcement_stage_2" requires "" costs 0 position 1 1}',
   '{ tech "reinforcement_stage_3" requires "reinforcement_stage_2" costs 1 position 3 1}',
   '{ tech "reinforcement_stage_4" requires "reinforcement_stage_3" costs 1 position 5 1}',
   '{ tech "reinforcement_stage_5" requires "reinforcement_stage_4" costs 1 position 7 1}'
  )
  Save "patch/resource/set/dynamic_campaign/unit_research_$f.set" ($lines -join [Environment]::NewLine)
  foreach($u in $allUnits){$manifest.Add($u)}
  $reports.Add([pscustomobject]@{Faction=$f;SourceRows=$rows.Count;UniqueUnits=0;Tech=7;DuplicateRows=$rows.Count-$allUnits.Count;PreservedOld=0;StageLinksBefore=0;StageLinksAfter=0;LocalRelayLinks=0;Width=8;Height=2;FreeRoots=0;MaxDepth=3;RP=0;Excluded=$allUnits.Count})
  continue
 }
 $ids=@{};foreach($u in $units){$ids[$u.ID]=$u}
 foreach($u in ($allUnits|Where-Object AssetStatus -ne 'Ready')){$manifest.Add($u)}
 $years=@($units.Year|Sort-Object -Unique)
 $phase=@{}; for($i=0;$i -lt $years.Count;$i++){$phase[$years[$i]]=$i}
 $categories=@($units.Category|Sort-Object -Unique)
 $y=2
 foreach($category in $categories){
  $items=@($units|Where-Object Category -eq $category)
  $families=@($items|Group-Object Family|Sort-Object @{E={($_.Group|Measure-Object -Minimum Order).Minimum}},Name)
  $lane=[System.Collections.Generic.List[object]]::new()
  foreach($fam in $families){
   $byEra=@{};foreach($year in $years){$byEra[$year]=@($fam.Group|Where-Object Year -eq $year|Sort-Object MinStage,Variant,Order,ID)}
   $maxChunk=0;foreach($year in $years){$maxChunk=[Math]::Max($maxChunk,[int][Math]::Ceiling($byEra[$year].Count/4.0))}
   for($chunk=0;$chunk -lt $maxChunk;$chunk++){
    $want=@{}
    foreach($year in $years){$want[$year]=@($byEra[$year]|Select-Object -Skip ($chunk*4) -First 4)}
    $slot=-1
    for($row=0;$row -lt $lane.Count;$row++){
     $ok=$true;foreach($year in $years){if($lane[$row][$year]+$want[$year].Count -gt 4){$ok=$false;break}}
     if($ok){$slot=$row;break}
    }
    if($slot -lt 0){$counts=@{};foreach($year in $years){$counts[$year]=0};$lane.Add($counts);$slot=$lane.Count-1}
    foreach($year in $years){
     foreach($u in $want[$year]){
      $u.X=4*$phase[$year]+$lane[$slot][$year]
      $u.Y=$y+$slot
      $lane[$slot][$year]++
     }
    }
   }
  }
  $y += $lane.Count+1
 }
 $old=Read-Z "set/dynamic_campaign/unit_research_$f.set"
 $oldNodes=@{}
 foreach($m in [regex]::Matches($old,'(?m)^[ \t]*\{"([^"\r\n]+)"\s*requires\s+"([^"]*)"\s*costs\s+(\d+)\s+position\s+(\d+)\s+(\d+)')){
  $id=$m.Groups[1].Value
  if($ids.ContainsKey($id)){
   $req=@($m.Groups[2].Value -split '\s+'|Where-Object {$_})
   if(@($req|Where-Object {!($ids.ContainsKey($_) -or $_ -in $techNames)}).Count -eq 0){
    $oldNodes[$id]=[pscustomobject]@{Cost=[int]$m.Groups[3].Value;Requires=$req}
   }
  }
 }
 $anchors=@{}
 foreach($category in $categories){
  $ordered=@($units|Where-Object Category -eq $category|Sort-Object Year,MinStage,@{E={if($_.Name -match 'officer_1|platoon_hq|regular|reserv|1st_battalion_1|inf_crate|medic|sapper'){0}else{1}}},Variant,Order)
  $anchors[$category]=$ordered[0]
 }
 foreach($fam in ($units|Group-Object Family,Category)){
  $prior=[System.Collections.Generic.List[object]]::new()
  foreach($u in ($fam.Group|Sort-Object Year,MinStage,Variant,Order,ID)){
   $p=$phase[$u.Year]
   $req=[System.Collections.Generic.List[string]]::new()
   $earlier=@($prior|Where-Object {$_.Year -lt $u.Year -and $_.Variant -eq $u.Variant})
   $same=@($prior|Where-Object Year -eq $u.Year)
   if($same.Count -gt 0){$req.Add($same[-1].ID)}
   elseif($earlier.Count -gt 0){$req.Add($earlier[-1].ID)}
   elseif($prior.Count -gt 0){$req.Add($prior[$prior.Count-1].ID)}
   else{
    $anchor=$anchors[$u.Category]
    # Independent first-year families remain separate; era progression is attached locally below.
   }
   if($p -gt 0){$req.Add(('reinforcement_stage_'+([Math]::Min(5,$p+2))))}
   $u.Requires=@($req|Select-Object -Unique)
   $baseCost=switch -Regex ($u.Category){
    '^01' {1;break}
    '^02' {1;break}
    '^03' {0;break}
    '^04' {1;break}
    '^05' {1;break}
    '^06' {1;break}
    '^07' {0;break}
    '^08' {2;break}
    '^09' {3;break}
    '^10' {2;break}
   }
   if($u.ID -eq $anchors[$u.Category].ID -and $p -eq 0 -and $u.Category -match '^(01|02|03|04|07)'){$baseCost=0}
   if($earlier.Count -gt 0){$baseCost=0}
   elseif($same.Count -gt 0){$baseCost=[Math]::Min(2,$baseCost+1)}
   $u.Cost=$baseCost
   if($oldNodes.ContainsKey($u.ID)){$u.Cost=$oldNodes[$u.ID].Cost;$u.Requires=$oldNodes[$u.ID].Requires}
   $prior.Add($u)
  }
 }
 $tech=@(
  [pscustomobject]@{ID='defense_level_1';Requires=@('reinforcement_stage_2');Cost=1;X=2;Y=0}
  [pscustomobject]@{ID='defense_level_2';Requires=@('reinforcement_stage_3','defense_level_1');Cost=5;X=4;Y=0}
  [pscustomobject]@{ID='defense_level_3';Requires=@('reinforcement_stage_4','defense_level_2');Cost=7;X=6;Y=0}
  [pscustomobject]@{ID='reinforcement_stage_2';Requires=@();Cost=0;X=1;Y=1}
  [pscustomobject]@{ID='reinforcement_stage_3';Requires=@('reinforcement_stage_2');Cost=1;X=3;Y=1}
  [pscustomobject]@{ID='reinforcement_stage_4';Requires=@('reinforcement_stage_3');Cost=1;X=5;Y=1}
  [pscustomobject]@{ID='reinforcement_stage_5';Requires=@('reinforcement_stage_4');Cost=1;X=7;Y=1}
 )
 if($f -eq 'bul' -and $ids.ContainsKey('squad_officer_1_con_15(bul)')){$tech[3].Requires=@('squad_officer_1_con_15(bul)')}
 $nodes=@($tech)+@($units)
 # Visual V2: factor redundant reinforcement edges into a local forest. A stage link is
 # drawn only for a representative root (or a paid/isolated root which should stay independent).
 $nodeLookup=@{};foreach($node in $nodes){$nodeLookup[$node.ID]=$node}
 function Has-PathToSet([string]$id,[hashtable]$targetSet,[hashtable]$lookup){
  $seen=@{};$pending=[System.Collections.Generic.Stack[string]]::new()
  foreach($d in @($lookup[$id].Requires)){$pending.Push($d)}
  while($pending.Count){
   $next=$pending.Pop();if($seen.ContainsKey($next)){continue};$seen[$next]=$true
   if($targetSet.ContainsKey($next)){return $true}
   if($lookup.ContainsKey($next)){foreach($d in @($lookup[$next].Requires)){$pending.Push($d)}}
  }
  return $false
 }
 $requiredGate=@{};$beforeGateLinks=0
 foreach($u in $units){
  foreach($gate in @($u.Requires|Where-Object {$_ -match '^reinforcement_stage_[345]$'})){
   $requiredGate[$u.ID]=$gate;$beforeGateLinks++
   if(!$oldNodes.ContainsKey($u.ID)){$u.Requires=@($u.Requires|Where-Object {$_ -ne $gate})}
  }
 }
 $localLinks=0
 foreach($stage in 3..5){
  $gate="reinforcement_stage_$stage"
  $targetSet=@{};foreach($u in $units){if($requiredGate[$u.ID] -eq $gate){$targetSet[$u.ID]=$true}}
  # Targets with another target ancestor inherit this gate transitively; only minimal roots need edges.
  $roots=@($units|Where-Object {$targetSet.ContainsKey($_.ID) -and !$oldNodes.ContainsKey($_.ID) -and !(Has-PathToSet $_.ID $targetSet $nodeLookup)})
  foreach($categoryGroup in ($roots|Group-Object Category)){
   $gatedFree=[System.Collections.Generic.List[object]]::new();$relayDepth=@{}
   # Prefer free unlocks near the top of each era/category; nearby free roots relay locally.
   $ordered=@($categoryGroup.Group|Sort-Object @{E={if($_.Cost -eq 0){0}else{1}}},Y,X,ID)
   foreach($u in $ordered){
    $near=@($gatedFree|Where-Object {$relayDepth[$_.ID] -lt 2}|Sort-Object @{E={ [Math]::Abs($_.Y-$u.Y)+[Math]::Abs($_.X-$u.X) }},Y,X,ID|Select-Object -First 1)
    if($near.Count -gt 0 -and ([Math]::Abs($near[0].Y-$u.Y)+[Math]::Abs($near[0].X-$u.X)) -le 6){
     $u.Requires=@($u.Requires)+@($near[0].ID);$localLinks++;$relayDepth[$u.ID]=1+$relayDepth[$near[0].ID]
    }else{
     # Independent priced roots retain their original direct gate rather than forcing extra purchases.
     $u.Requires=@($u.Requires)+@($gate);$relayDepth[$u.ID]=0
    }
    if($u.Cost -eq 0){$gatedFree.Add($u)}
   }
  }
 }
 $afterGateLinks=@($units|Where-Object {$_.Requires -match '^reinforcement_stage_[345]$'}).Count
 # Verify every previous stage requirement is still a transitive prerequisite, not just reachable in UI.
 foreach($id in $requiredGate.Keys){
  $check=@{};$check[$requiredGate[$id]]=$true
  if(!(Has-PathToSet $id $check $nodeLookup)){throw "$f $id lost era gate $($requiredGate[$id])"}
 }
 $graph=@{}
 $coords=@{}
 foreach($u in $nodes){
  if($graph.ContainsKey($u.ID)){throw "$f duplicate node $($u.ID)"}
  $graph[$u.ID]=$u
  $key="$($u.X),$($u.Y)"
  if($coords.ContainsKey($key)){throw "$f coordinate conflict $key"}
  $coords[$key]=$u.ID
 }
 foreach($u in $nodes){
  foreach($r in $u.Requires){if(!$graph.ContainsKey($r)){throw "$f $($u.ID) depends on absent $r"}}
  if($u.Cost -lt 0 -or $u.X -lt 0 -or $u.Y -lt 0){throw "$f invalid value"}
 }
 $done=@{};$remaining=@($nodes);$pass=0
 while($remaining.Count -gt 0){
  $unlocked=@($remaining|Where-Object {@($_.Requires|Where-Object {!$done.ContainsKey($_)}).Count -eq 0})
  if($unlocked.Count -eq 0){throw "$f cycle among $($remaining.ID -join ', ')"}
  foreach($n in $unlocked){$done[$n.ID]=$true}
  $remaining=@($remaining|Where-Object {!$done.ContainsKey($_.ID)})
  $pass++
 }
 $lines=[System.Collections.Generic.List[string]]::new()
 $lines.Add('{IconGap 28}')
 $lines.Add('; WW1 Polish: generated from this installed faction roster. Era columns are relative to its starting period.')
 $lines.Add('; Reinforcements and defence retain vanilla/mod research identifiers and costs.')
 foreach($t in $tech){$lines.Add(('{{ tech "{0}" requires "{1}" costs {2} position {3} {4}}}' -f $t.ID,($t.Requires -join ' '),$t.Cost,$t.X,$t.Y))}
 foreach($cat in $categories){
  $lines.Add('');$lines.Add("; --- $cat ---")
  foreach($u in ($units|Where-Object Category -eq $cat|Sort-Object Y,X,ID)){
   $line='{{"{0}" requires "{1}" costs {2} position {3} {4}}}' -f $u.ID,($u.Requires -join ' '),$u.Cost,$u.X,$u.Y
   $lines.Add($line)
   $manifest.Add($u)
  }
 }
 Save "patch/resource/set/dynamic_campaign/unit_research_$f.set" ($lines -join [Environment]::NewLine)
 $reports.Add([pscustomobject]@{Faction=$f;SourceRows=$rows.Count;UniqueUnits=$units.Count;Tech=$tech.Count;DuplicateRows=$rows.Count-$allUnits.Count;AIOnly=@($allUnits|Where-Object AssetStatus -eq 'AI-only').Count;Excluded=@($allUnits|Where-Object AssetStatus -notin @('Ready','AI-only')).Count;PreservedOld=$oldNodes.Count;StageLinksBefore=$beforeGateLinks;StageLinksAfter=$afterGateLinks;LocalRelayLinks=$localLinks;Width=1+($nodes.X|Measure -Maximum).Maximum;Height=1+($nodes.Y|Measure -Maximum).Maximum;FreeRoots=@($units|Where-Object {$_.Requires.Count -eq 0 -and $_.Cost -eq 0}).Count;MaxDepth=$pass-1;RP=($units.Cost|Measure -Sum).Sum})
}
$stageSchedules=@{
 short=@(1,13,16,25,38,48,55,84)
 normal=@(1,6,10,13,16,19,25,30,38,42,48,50,55,84)
 long=@(1,3,6,8,10,12,13,16,18,19,21,24,25,26,29,30,31,35,38,40,42,48,50,55,84)
 very_long=@(1,2,3,4,5,6,8,10,12,13,14,15,16,17,18,19,20,21,24,25,26,28,29,30,31,35,36,37,38,40,42,45,48,50,55,60,65,70,75,84)
 unlimited=@(1,2,3,4,5,6,8,10,12,13,14,15,16,17,18,19,20,21,24,25,26,28,29,30,31,35,36,37,38,40,42,45,48,50,55,60,65,70,75,84)
}
foreach($duration in $stageSchedules.Keys){
 $p="set/dynamic_campaign/duration_$duration.set"
 $t=Read-Z $p
 $stages=$stageSchedules[$duration]
 $stageLines=for($i=0;$i -lt $stages.Count;$i++){'{0}:{1}' -f $i,$stages[$i]}
 $mapping=$stageLines -join ' '
 if($stages[-1] -lt 84){throw "Late era not reachable: $duration"}
 if([regex]::Matches($t,'\{ResearchStages\s+"[^"]+"\}').Count -ne 1){throw "Ambiguous progression mapping $duration"}
 $t=$t -replace '\{ResearchStages\s+"[^"]+"\}',('{ResearchStages "'+$mapping+'"}')
 Save "patch/resource/$p" $t
}
# USA is isolated only inside Conquest; globally defined faction remains untouched.
$values=Read-Z 'set/dynamic_campaign/values.set'
$usaMatches=[regex]::Matches($values,'(?m)^[ \t]*"(?:usa [a-z]+|[a-z]+ usa)"[ \t]*\r?\n')
if($usaMatches.Count -ne 10){throw "Unexpected USA matchup count: $($usaMatches.Count)"}
$values=$values -replace '(?m)^[ \t]*"(?:usa [a-z]+|[a-z]+ usa)"[ \t]*\r?\n',''
Save 'patch/resource/set/dynamic_campaign/values.set' $values
$usaIncludes=[regex]::Matches($roster,'(?m)^[ \t]*\(include\s+"conquest/(?:inf|units)_usa_ww1\.set"\)[ \t]*\r?\n')
if($usaIncludes.Count -ne 2){throw "Unexpected USA Conquest includes count"}
$roster=$roster -replace '(?m)^[ \t]*\(include\s+"conquest/(?:inf|units)_usa_ww1\.set"\)[ \t]*\r?\n',''
Save 'patch/resource/set/multiplayer/units/roster_conquest.set' $roster
if(!$AuditOnly){
 $excluded | Export-Csv -LiteralPath (Join-Path $Output 'excluded_roster_ids.csv') -NoTypeInformation -Encoding utf8
 $breedAdds | Export-Csv -LiteralPath (Join-Path $Output 'breed_declarations_added.csv') -NoTypeInformation -Encoding utf8
 $fixes | Export-Csv -LiteralPath (Join-Path $Output 'roster_fixes.csv') -NoTypeInformation -Encoding utf8
 $manifest|Select-Object Faction,ID,Name,Category,Family,Variant,Kind,Macro,Year,MinStage,MaxStage,Source,Occurrences,AssetStatus,AIOnly,MissingBreeds,MissingArgs,MissingDeclarations,MissingVehicles,X,Y,Cost,@{N='Requires';E={$_.Requires -join ' '}} | Export-Csv -LiteralPath (Join-Path $Output 'research_manifest.csv') -NoTypeInformation -Encoding utf8
 $duplicates | Export-Csv -LiteralPath (Join-Path $Output 'duplicate_roster_ids.csv') -NoTypeInformation -Encoding utf8
 Save 'validation.json' ($reports|ConvertTo-Json -Depth 4)
}
$reports|Format-Table -AutoSize
"Total manifest nodes: $($manifest.Count); $($duplicates.Count) duplicate ID groups; $($excluded.Count) unavailable source rows."
} finally {$z.Dispose()}
