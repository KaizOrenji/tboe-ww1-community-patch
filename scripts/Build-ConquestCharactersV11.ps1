param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$PackageRoot,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object System.Text.UTF8Encoding($false)
function Write-Text($rel,$s){$f=Join-Path $OutputRoot $rel; [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null; [IO.File]::WriteAllText($f,$s,$utf8)}
function ReadZip($zip,$rel){$e=$zip.GetEntry($rel);if(!$e){throw "Missing $rel"};$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function ReadEffective($rel){$p=Join-Path $PackageRoot ('resource/'+$rel);if(Test-Path $p){[IO.File]::ReadAllText($p,$utf8)}else{ReadZip $set $rel}}
function Quote($s){'"'+$s.Replace('\','\\').Replace('"','\"')+'"'}
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/set.pak'));$skins=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/humanskin.pak'));$icons=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/interface.pak'))
$skinSet=@{};foreach($e in $skins.Entries){if($e.Name.EndsWith('.def')){$skinSet[[IO.Path]::GetFileNameWithoutExtension($e.Name)]=$true}}
$specs=Import-Csv -Delimiter '|' -LiteralPath (Join-Path $PSScriptRoot 'character-candidates-v11.txt') -Encoding utf8
$localeCols=[ordered]@{default='English';fr='French';de='German';es='Spanish';it='Italian';pl='Polish';ru='Russian';ua='Ukrainian';tr='Turkish';ch='Chinese'}
$rows=@();$generated=@();$extraDeclarations=@();$idsGlobal=@{};$existingCounts=@{}
try{
 foreach($g in ($specs|Group-Object Faction)){
  $f=$g.Name;$unitRel="set/multiplayer/units/conquest/units_${f}_ww1.set";$units=ReadEffective $unitRel;$treeRel="set/dynamic_campaign/unit_research_${f}.set";$tree=ReadEffective $treeRel;$infRel="set/multiplayer/units/conquest/inf_${f}_ww1.set";$inf=ReadEffective $infRel;$infOriginal=$inf
  $oldPositions=@([regex]::Matches($tree,'\bposition\s+(-?\d+)\s+(-?\d+)'));$existingCounts[$f]=$oldPositions.Count
  $anchorPattern=if($f -eq 'eng'){'(?m)^; --- 0[5-9] [^\r\n]+'}else{'(?m)^; --- 0[3-9] [^\r\n]+'};$anchor=[regex]::Match($tree,$anchorPattern);if(!$anchor.Success){throw "Missing next category anchor $f"};$before=$tree.Substring(0,$anchor.Index);$after=$tree.Substring($anchor.Index);$cutY=([regex]::Matches($after,'\bposition\s+(-?\d+)\s+(-?\d+)')|%{[int]$_.Groups[2].Value}|Measure-Object -Minimum).Minimum
  $shift=$g.Count+1;$after=[regex]::Replace($after,'\bposition\s+(-?\d+)\s+(-?\d+)',{param($m)'position '+$m.Groups[1].Value+' '+([int]$m.Groups[2].Value+$shift)})
  $unitAdd="`n; WW1 Polish V11 - source-backed distinctive infantry groups`n";$researchAdd="; --- V11 source-backed additions ---`n";$y=$cutY;$fRows=@()
  foreach($spec in $g.Group){
   if($spec.Slug -eq 'russian_medics'){$researchAdd+="; --- 03 Medical ---`n"};$crew=@($spec.Crew.Split(',')|ForEach-Object{$split=$_.Split(':');[pscustomobject]@{Breed=$split[0];Count=[int]$split[1]}})
   $yrs=@($spec.Years.Split(',')|ForEach-Object{[int]$_});$prev='';$previousYear=0
   foreach($year in $yrs){$slug=$spec.Slug.ToLowerInvariant();$name="squad_ww1polish_${slug}_${year}_con";$id="$name($f)";if($units.Contains('"'+$id+'"') -or $tree.Contains('"'+$id+'"') -or $idsGlobal.ContainsKey($id)){throw "Duplicate id $id"};$idsGlobal[$id]=$true
    $cost=0;$portrait='';$breedList=@();$actorCount=0
    foreach($c in $crew){$breedPath="set/breed/mp/$f/$year/$($c.Breed).set";$raw=ReadZip $set $breedPath;$skin=[regex]::Match($raw,'\{skin "([^"\r\n]+)"\}').Groups[1].Value;$portraitName=[regex]::Match($raw,'\{portrait "([^"\r\n]+)"\}').Groups[1].Value
     if(!$skinSet.ContainsKey($skin)){throw "Missing exact existing skin $skin in $breedPath"};if(!$portrait -and $icons.GetEntry('interface/scene/portrait/'+$portraitName+'.png')){$portrait=$portraitName}
     if($units -match ('(?<![A-Za-z0-9_])'+[regex]::Escape($c.Breed)+'(?=:\d+)')){throw "Existing recruitable roster already references $($c.Breed) in $f; reconsider duplication"}
     $key="mp/$f/$year/$($c.Breed)";$decl=[regex]::Match($inf,'(?m)^\{"'+[regex]::Escape($key)+'"[^\r\n]+')
     if(!$decl.Success){
      if($f -ne 'ita' -or $year -ne 1918 -or $c.Breed -notin @('ita_ardito_1','ita_ardito_2')){throw "Missing declaration $key"};
      $old=[regex]::Match($inf,'(?m)^\{"mp/ita/191[56]/'+[regex]::Escape($c.Breed)+'"[^\r\n]+');if(!$old.Success){throw "No old intended declaration for $key"};$template=[regex]::Match($inf,'(?m)^\{"mp/ita/1918/ita_ardito_3"[^\r\n]+');if(!$template.Success){throw 'Missing exact-year role-template declaration'};$line=$template.Value.Replace('mp/ita/1918/ita_ardito_3',$key);$inf=$inf.TrimEnd()+"`n"+$line+"`n";$extraDeclarations+=$key;$decl=[regex]::Match($inf,'(?m)^\{"'+[regex]::Escape($key)+'"[^\r\n]+')
     }
     $price=[regex]::Match($decl.Value,'\bcost\((\d+)\)').Groups[1].Value;if($price -notmatch '^\d+$'){throw "Missing source actor price $key"};$cost+=[int]$price*$c.Count;$actorCount+=$c.Count;$breedList+=[pscustomobject]@{Name=$c.Breed;Count=$c.Count;Path=$breedPath;Skin=$skin;Portrait=$portraitName;Price=[int]$price}
    };if(!$portrait){throw "Missing valid source portrait $id"}
    $eraIdx=switch($year){1914{0};1915{1};1916{2};1917{3};1918{3}};if($f -eq 'ita'){$eraIdx--};$x=[Math]::Max(0,$eraIdx*4)
    $requires=if($prev){$prev+' reinforcement_stage_'+($eraIdx+2)}elseif($eraIdx -gt 0){'reinforcement_stage_'+([Math]::Min(5,$eraIdx+2))}else{''};$requires=$requires.Replace('reinforcement_stage_6','reinforcement_stage_5')
    $stage=if($year -eq 1914){1}elseif($year -eq 1915){12}elseif($year -eq 1916){25}elseif($year -eq 1917){31}else{48};$maxStage=if($f -eq 'rus'){switch($year){1914{12};1915{24};1916{30};1917{99}}}else{switch($year){1914{12};1915{24};1916{47};1918{99}}}
    $rp=if($slug -eq 'russian_medics'){0}elseif($slug -eq 'arditi'){2}else{1};$args=for($i=0;$i -lt $crew.Count;$i++){"c$($i+1)($($crew[$i].Breed):$($crew[$i].Count))"}
    $unitAdd+='("squad_with'+$crew.Count+'types_conquest" side('+$f+') period('+$year+') min_stage('+$stage+') max_stage('+$maxStage+') name('+$name+') '+($args -join ' ')+')'+"`n"
    $researchAdd+='{"'+$id+'" requires "'+$requires+'" costs '+$rp+' position '+$x+' '+$y+'}'+"`n"
    $role=if($slug -eq 'canadian_engineers'){'Engineering'}elseif($slug -eq 'russian_medics'){'Medical'}else{'Infantry (dismounted)'};$row=[pscustomobject]@{ID=$id;Faction=$f;Slug=$slug;Year=$year;Period=if($year -le 1915){'early'}elseif($year -eq 1916){'mid'}else{'late'};Crew=$breedList;BaseCost=$cost;ActorCount=$actorCount;CP=$actorCount;CW=2;RP=$rp;Role=$role;Group=if($role -eq 'Infantry (dismounted)'){'inf1'}else{'inf2'};AI=if($role -eq 'Infantry (dismounted)'){'infantry'}else{'support'};Content=($crew|ForEach-Object{'mp/'+$f+'/'+$year+'/'+$_.Breed+':'+$_.Count}) -join ' ';Portrait=$portrait;English=$spec.English+' ('+$year+')';Locales=([ordered]@{})}
    foreach($l in $localeCols.Keys){$row.Locales[$l]=$spec.($localeCols[$l])+' ('+$year+')'};$rows+=$row;$fRows+=$row;$prev=$id;$previousYear=$year
   };$y++
  }
  $u=$units.TrimEnd()+"`n"+$unitAdd;$t=$before+$researchAdd+"`n"+$after
  $nodes=@([regex]::Matches($t,'(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+\d+\s+position\s+(\d+)\s+(\d+)\}'))
  if($nodes.Count -ne $oldPositions.Count+$fRows.Count){throw "Unexpected tree node count $f $($nodes.Count)"};$nodeMap=@{};$coords=@{};foreach($n in $nodes){$id=$n.Groups[1].Value;$xy=$n.Groups[3].Value+','+$n.Groups[4].Value;if($nodeMap.ContainsKey($id) -or $coords.ContainsKey($xy)){throw "Duplicate node / coord $f $id $xy"};$nodeMap[$id]=$n;$coords[$xy]=$true}
  foreach($n in $nodes){foreach($p in ($n.Groups[2].Value.Split(' ',[StringSplitOptions]::RemoveEmptyEntries))){if(!$nodeMap.ContainsKey($p)){throw "Missing prerequisite $f $p"}}}
  foreach($row in $fRows){if(!$nodeMap.ContainsKey($row.ID) -or ([regex]::Matches($u,'\bname\('+[regex]::Escape(($row.ID -replace '\([^)]+\)$',''))+'\)')).Count -ne 1){throw "Cross-link failure $($row.ID)"}}
  # All inherited original research prerequisites preserved by position-only shift.
  Write-Text ('resource/'+$unitRel) $u;Write-Text ('resource/'+$treeRel) $t;$generated+=('resource/'+$unitRel),('resource/'+$treeRel)
  if($inf -cne $infOriginal){Write-Text ('resource/'+$infRel) $inf;$generated+=('resource/'+$infRel)}
 }
 foreach($lang in $localeCols.Keys){$sout='msgid ""'+"`n"+'msgstr ""'+"`n"+'"Content-Type: text/plain; charset=UTF-8\n"'+"`n`n";foreach($r in $rows){$sout+='msgctxt '+(Quote ('desc/squad/'+$r.ID))+"`n"+'msgid '+(Quote $r.English)+"`n"+'msgstr '+(Quote $(if($lang -eq 'default'){''}else{$r.Locales[$lang]}))+"`n`n"};$ext=if($lang -eq 'default'){'pot'}else{'po'};$rel="localizations/$lang/interface/text/desc/desc_squad_ww1polish_characters_v11.$ext";Write-Text $rel $sout;$generated+=$rel}
 Write-Text 'manifest.json' ($rows|ConvertTo-Json -Depth 10)
 Write-Text 'manifest.csv' (($rows|Select-Object ID,Faction,Year,Period,Content,BaseCost,ActorCount,CP,CW,RP,Group,Role,AI,Portrait,English|ConvertTo-Csv -NoTypeInformation) -join [Environment]::NewLine)
 Write-Text 'validation.json' (([ordered]@{Count=$rows.Count;Factions=@($rows|Group-Object Faction|ForEach-Object{[ordered]@{Faction=$_.Name;New=$_.Count;PreviousNodes=$existingCounts[$_.Name]}});ExtraDeclarations=$extraDeclarations;Generated=$generated;Notes='All exact source breeds/skin definitions and at least one source portrait verified. Existing roster checked against breed-family reuse. Existing research node IDs, prerequisites and costs preserved; only rows below the relevant insertion category shifted. No live test. The Skirmish agent generates shared native cards. Game-only content.'}|ConvertTo-Json -Depth 8))
}finally{$set.Dispose();$skins.Dispose();$icons.Dispose()}