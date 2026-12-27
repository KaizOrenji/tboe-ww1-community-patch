param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object System.Text.UTF8Encoding($false)
function ReadEntry($e){$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function Output($relative,$content){$file=Join-Path $OutputRoot $relative;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))|Out-Null;[IO.File]::WriteAllText($file,$content,$utf8)}
function DistSq($a,$b){return (($a.X-$b.X)*($a.X-$b.X)+($a.Y-$b.Y)*($a.Y-$b.Y))}
$zip=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/map/multi.pak'))
$mapPath='multi/8v8_namur/map';$audit=@();$generated=@()
try{
 $map=ReadEntry ($zip.GetEntry($mapPath));$allPlayer=@([regex]::Matches($map,'\{Player (\d+)\}')|ForEach-Object {$_.Groups[1].Value});
 $bad=@([regex]::Matches($map,'(?ms)^\t\{(?:Entity|Human)\s+([^\r\n]+)\r?\n(?:(?!^\t\}).)*?\{Player 7\}(?:(?!^\t\}).)*?^\t\}'));
 if($bad.Count -ne 25 -or @($bad|Where-Object {$_.Groups[1].Value -notmatch '^"cow" 0x[0-9a-f]+$'}).Count -or @($allPlayer|Where-Object {$_ -notin @('0','7')}).Count){throw 'Map assignments changed, review before neutralizing'}
 $mapFixed=$map.Replace('{Player 7}','{Player 0}');if($mapFixed -match '\{Player [1-9]'){throw 'Non-neutral player assignment remains'}
 Output ('resource/map/'+$mapPath) $mapFixed;$generated+=('resource/map/'+$mapPath)
 # Positions of every decoration/prop for clearance checks; use only the source map's existing spawn corridors.
 $num='-?[\d.]+'; $sourceEntities=@([regex]::Matches($map,'(?ms)^\t\{Entity "([^"]+)" [^\r\n]+.*?\{Position ('+$num+') ('+$num+')(?: [\d.-]+)?\}.*?^\t\}')|ForEach-Object{[pscustomobject]@{Name=$_.Groups[1].Value;X=[double]$_.Groups[2].Value;Y=[double]$_.Groups[3].Value}})
 $pather=[regex]::Match($map,'\{pather ('+$num+') ('+$num+') ('+$num+') ('+$num+')\}');if(-not $pather.Success){throw 'Pather bounds unavailable'};$bounds=@(1..4|%{[double]$pather.Groups[$_].Value})
 $obstacles=@($sourceEntities|Where-Object {$_.Name -notmatch '^(road_|ground_pattern_)'})
 $spawnRE='(?ms)^\t\{Entity "map_point" (0x[0-9a-f]+)\s+\{Position ('+$num+') ('+$num+')\}\s+\{xform zl ('+$num+')\}\s+\{Extender "map_point"\s+\{name ([ab][1-8])\}\s+\{team ([ab])\}(?:(?!^\t\}).)*?\{order (\d+)\}\s+\{visor SpawnPoint\}(?:(?!^\t\}).)*?\{Player 0\}\s+\{MID (\d+)\}\s*^\t\}'
 foreach($mode in @('battle_zones','ammunition')){
  $rel="multi/8v8_namur/$mode.mi";$mission=ReadEntry ($zip.GetEntry($rel));$p=@{};$original=@([regex]::Matches($mission,$spawnRE))
  if($original.Count -ne 8 -or $mission -match '\{Player [1-9]' -or $mission -notmatch '\{Players\s+\{count 17\}') {throw "Unexpected mission/player layout $rel"}
  foreach($m in $original){$n=$m.Groups[5].Value; if($p.ContainsKey($n)){throw 'Duplicate spawn name'};$p[$n]=[pscustomobject]@{Name=$n;X=[double]$m.Groups[2].Value;Y=[double]$m.Groups[3].Value;Heading=[double]$m.Groups[4].Value;Match=$m}}
  $usedHex=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase);[regex]::Matches($map+$mission,'0x[0-9a-fA-F]+')|%{[void]$usedHex.Add($_.Value)}
  $nextHex=0x8000;$nextMID=([regex]::Matches($mission,'\{MID (\d+)\}')|%{[int]$_.Groups[1].Value}|Measure-Object -Maximum).Maximum+1
  $newBlocks=@();$newPoints=@();
  foreach($team in @('a','b')){
   $n=5
   foreach($pair in @(@(1,2),@(3,4))){
    $s1=$p[$team+$pair[0]];$s2=$p[$team+$pair[1]];if(-not $s1 -or -not $s2){throw 'Original pair missing'}
    $dx=$s2.X-$s1.X;$dy=$s2.Y-$s1.Y;$len=[math]::Sqrt($dx*$dx+$dy*$dy);
    if($len -lt 600){throw 'Spawn pair too close for 2 more points'}
    $ux=$dx/$len;$uy=$dy/$len
    $localObstacles=@($obstacles|Where-Object {$_.X -ge ([Math]::Min($s1.X,$s2.X)-650) -and $_.X -le ([Math]::Max($s1.X,$s2.X)+650) -and $_.Y -ge ([Math]::Min($s1.Y,$s2.Y)-650) -and $_.Y -le ([Math]::Max($s1.Y,$s2.Y)+650)})
    foreach($fraction in @(0.33,0.67)){
     $cx=$s1.X+$dx*$fraction;$cy=$s1.Y+$dy*$fraction;$best=$null;$bestScore=-1
     foreach($s in @(-50,0,50)){foreach($offset in @(0,-100,100,-200,200,-300,300,-400,400)){
      $cand=[pscustomobject]@{X=[Math]::Round($cx+$ux*$s-$uy*$offset,2);Y=[Math]::Round($cy+$uy*$s+$ux*$offset,2)}
      if($cand.X -lt $bounds[0]+100 -or $cand.Y -lt $bounds[1]+100 -or $cand.X -gt $bounds[2]-100 -or $cand.Y -gt $bounds[3]-100){continue}
      $nearestSpawn=[double]::PositiveInfinity;foreach($other in $p.Values){$nearestSpawn=[Math]::Min($nearestSpawn,(DistSq $cand $other))}
      if($nearestSpawn -lt 180*180){continue}
      $nearestProp=[double]::PositiveInfinity;foreach($prop in $localObstacles){$nearestProp=[Math]::Min($nearestProp,(DistSq $cand $prop))}
      if($nearestProp -lt 100*100){continue}
      $score=[Math]::Min([Math]::Sqrt($nearestProp),500)+[Math]::Min([Math]::Sqrt($nearestSpawn),400)-0.25*[Math]::Abs($offset)-0.2*[Math]::Abs($s)
      if($score -gt $bestScore){$bestScore=$score;$best=[pscustomobject]@{X=$cand.X;Y=$cand.Y;PropDistance=[math]::Round([Math]::Sqrt($nearestProp),2);SpawnDistance=[math]::Round([Math]::Sqrt($nearestSpawn),2)}}
     }}
     if(-not $best){throw "No clear spawn position $mode $team$n"}
     $name=$team+$n;$mid=$nextMID;$nextMID++
     do{$eid=('0x{0:x}' -f $nextHex);$nextHex++}while($usedHex.Contains($eid));[void]$usedHex.Add($eid)
     $m=$s1.Match;$block=$m.Value.Replace($m.Groups[1].Value,$eid).Replace('{name '+$s1.Name+'}','{name '+$name+'}').Replace('{order '+$m.Groups[7].Value+'}','{order '+$n+'}').Replace('{MID '+$m.Groups[8].Value+'}','{MID '+$mid+'}');
     $oldPos='{Position '+$m.Groups[2].Value+' '+$m.Groups[3].Value+'}';$newPos='{Position '+$best.X.ToString([Globalization.CultureInfo]::InvariantCulture)+' '+$best.Y.ToString([Globalization.CultureInfo]::InvariantCulture)+'}';$block=$block.Replace($oldPos,$newPos)
     $newBlocks+=$block;$p[$name]=[pscustomobject]@{Name=$name;X=$best.X;Y=$best.Y;Heading=$s1.Heading};
     $newPoints+=[pscustomobject]@{Name=$name;X=$best.X;Y=$best.Y;Entity=$eid;MID=$mid;Clearance=$best.PropDistance;NearestSpawn=$best.SpawnDistance};$n++
    }
   }
  }
  $lineEnd=if($mission.Contains("`r`n")){"`r`n"}else{"`n"};$insert=$original[-1].Index+$original[-1].Length;$fixed=$mission.Insert($insert,$lineEnd+($newBlocks -join $lineEnd));
  $checked=@([regex]::Matches($fixed,$spawnRE));$names=@($checked|%{$_.Groups[5].Value});$orders=@($checked|%{$_.Groups[6].Value+$_.Groups[7].Value});
  if($checked.Count -ne 16 -or @($names|Sort-Object -Unique).Count -ne 16 -or @($orders|Sort-Object -Unique).Count -ne 16 -or @($names|? {$_ -match '^a'}).Count -ne 8 -or @($names|? {$_ -match '^b'}).Count -ne 8){throw "Validation failed: $mode"}
  if($fixed.Remove($insert,($lineEnd+($newBlocks -join $lineEnd)).Length) -cne $mission){throw 'Original mission content changed'}
  Output ('resource/map/'+$rel) $fixed;$generated+=('resource/map/'+$rel)
  $info=";SDL`n{game`n`t{maxPlayers 16}`n`t{mission_options`n`t`t{selects`n`t`t`t{`"weather_options_choices`"`n`t`t`t`t{options `"any_weather`" `"day_weather`" `"night_weather`"}`n`t`t`t`t{selected `"any_weather`"}`n`t`t`t}`n`t`t}`n`t}`n}`n";
  $infoRel='resource/map/'+($rel -replace '\.mi$','.info');Output $infoRel $info;$generated+=$infoRel;
  $finiteClearance=@($newPoints|%{if([double]::IsInfinity($_.Clearance)){$_|Add-Member -NotePropertyName Clearance -NotePropertyValue 650 -Force};$_})
  $audit+=[pscustomobject]@{Mode=$mode;OriginalSpawns=8;PatchedSpawns=16;MaxPlayers=16;Names=$names;NewPoints=$finiteClearance;MinimumSpawnClearance=180;MinimumPropClearance=100;MissionPlayerTableCount=17}
 }
}finally{$zip.Dispose()}
$localization='localizations/default/interface/text/mission/multi/8v8_namur.pot';$source=[IO.File]::ReadAllText((Join-Path $ModRoot $localization),$utf8);$wrong='msgctxt "mission/multi/4v4_vitebsk/night_weather"';$correct='msgctxt "mission/multi/8v8_namur/night_weather"';if(([regex]::Matches($source,[regex]::Escape($wrong))).Count -ne 1 -or $source.Contains($correct)){throw 'Namur night localization already repaired or changed; review'}; Output $localization ($source.Replace($wrong,$correct));$generated+=$localization
# Mission display name: the upstream beta lacks this string.
$nameRel='localizations/default/interface/text/mission_ww1_namur.pot'
$namePot=@('msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\n"','','msgctxt "mission/multi/8v8_namur/name"','msgid "Namur"','msgstr ""','') -join "`n"
Output $nameRel $namePot;$generated+=$nameRel

# Localized mission label and weather options for the supported languages.
$localized = @'
{"fr":["Namur","Sélectionnez les conditions météorologiques de la bataille :","Toutes conditions météorologiques","Jour","Nuit"],"de":["Namur","Wähle die Wetterbedingungen für die Schlacht:","Beliebige Wetterbedingungen","Tag","Nacht"],"es":["Namur","Selecciona las condiciones meteorológicas de la batalla:","Cualquier condición meteorológica","Día","Noche"],"it":["Namur","Seleziona le condizioni meteo della battaglia:","Qualsiasi condizione meteo","Giorno","Notte"],"pl":["Namur","Wybierz warunki pogodowe bitwy:","Dowolne warunki pogodowe","Dzień","Noc"],"ru":["Намюр","Выберите погодные условия для боя:","Любые погодные условия","День","Ночь"],"ua":["Намюр","Виберіть погодні умови для бою:","Будь-які погодні умови","День","Ніч"],"tr":["Namur","Muharebe için hava koşullarını seçin:","Herhangi bir hava koşulu","Gündüz","Gece"],"ch":["那慕尔","选择战斗的天气条件：","任意天气条件","白天","夜晚"]}
'@ | ConvertFrom-Json
$keys=@('name','weather_options_choices','any_weather','day_weather','night_weather')
$english=@('Namur','Select the weather conditions for the battle:','Any weather conditions','Daytime','Nighttime')
foreach($locale in $localized.PSObject.Properties){
 $po=@('msgid ""','msgstr ""',('"Language: '+$locale.Name+'\n"'),'"Content-Type: text/plain; charset=UTF-8\n"','')
 for($i=0;$i -lt $keys.Count;$i++){ $po+=@(('msgctxt "mission/multi/8v8_namur/'+$keys[$i]+'"'),('msgid "'+$english[$i]+'"'),('msgstr "'+$locale.Value[$i]+'"'),'') }
 $relative='localizations/'+$locale.Name+'/interface/text/mission_ww1_namur.po';Output $relative ($po -join "`n");$generated+=$relative
}
Output 'validation.json' (([ordered]@{NeutralizedMapPlayers=25;Entities=@($bad|ForEach-Object{$_.Groups[1].Value});PatchFiles=$generated;MissionAudit=$audit;PatherBounds=$bounds;MapEntityCount=$sourceEntities.Count;Notes='Native 16-player metadata and unique 8+8 spawn layout; 25 cows moved to neutral map owner 0; original mission bytes preserved aside from 8 inserted SpawnPoint blocks per mode. Static coordinate bounds and decoration-clearance checks; engine pathability and live 8v8 not yet tested.'}|ConvertTo-Json -Depth 10))