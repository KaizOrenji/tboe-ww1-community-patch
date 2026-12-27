param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$PackageRoot,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object System.Text.UTF8Encoding($false)
function Write-Text($rel,$s){$f=Join-Path $OutputRoot $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null;[IO.File]::WriteAllText($f,$s,$utf8)}
function ReadZip($zip,$rel){$e=$zip.GetEntry($rel);if(!$e){throw "Missing $rel"};$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function ReadEffective($rel){$p=Join-Path $PackageRoot ('resource/'+$rel);if(Test-Path $p){[IO.File]::ReadAllText($p,$utf8)}else{ReadZip $set $rel}}
function ReadNodes($tree){[regex]::Matches($tree,'(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+(\d+)\s+position\s+(\d+)\s+(\d+)\}') }
$specs=@(
 [pscustomobject]@{ID='squad_ww1polish_russo_balt_car_con(rus)';Faction='rus';Year=1914;Stage=1;Asset='russo-balt';Crew='rus_motor_crew';Role='Passenger car';Cost=150;CP=2;CW=2;RP=1;X=0;Requires='';Evidence='https://svki.rosguard.gov.ru/uploads/2021/11/sbornik_210_i_5_let_vng.pdf#page=76'},
 [pscustomobject]@{ID='squad_ww1polish_fordt_truck_con(eng)';Faction='eng';Year=1918;Stage=48;Asset='fordt-truck';Crew='eng_motor_crew';Role='Transport';Cost=150;CP=2;CW=2;RP=1;X=12;Requires='squad_berliet_con_eng_18(eng)';Evidence='https://www.awm.gov.au/collection/A01441'}
)
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/set.pak'))
$veh=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'))
$icons=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/interface.pak'))
$report=@()
try{
 foreach($s in $specs){
   $f=$s.Faction;$id=$s.ID;$ur=('set/multiplayer/units/conquest/units_'+$f+'_ww1.set');$tr="set/dynamic_campaign/unit_research_$f.set";$u=ReadEffective $ur;$t=ReadEffective $tr;$inf=ReadEffective ('set/multiplayer/units/conquest/inf_'+$f+'_ww1.set')
   $defs=@($veh.Entries|Where-Object Name -eq ($s.Asset+'.def'));if($defs.Count-ne 1){throw "Missing or ambiguous source asset $($s.Asset)"};$def=ReadZip $veh $defs[0].FullName
   if($def -notmatch 'properties/car\.ext' -or $def -match 'properties/resupply\.inc'){throw "Not a native passenger or transport car $id"}
   $mdl=($defs[0].FullName -replace '\.def$','.mdl');if(!$veh.GetEntry($mdl)){throw "Missing exact model $mdl"}
   $crew="mp/$f/$($s.Year)/$($s.Crew)";if(!$set.GetEntry("set/breed/$crew.set")){throw "Missing source crew $crew"}
   $decl=[regex]::Match($inf,'(?m)^\{"'+[regex]::Escape($crew)+'"[^\r\n]*\bcost\((\d+)\)');if(!$decl.Success){throw "Missing exact crew price declaration $crew"}
   for($i=0;$i-lt 4;$i++){if(!$icons.GetEntry(('interface/scene/unit_icon/{0}_{1:00}.png'-f $s.Asset,$i))){throw "Missing exact source UI frame $($s.Asset) $i"}}
   $assetPattern='(?m)(?:\bvehicle\(|^\{")'+[regex]::Escape($s.Asset)+'(?=[\)"])'
   foreach($roster in Get-ChildItem (Join-Path $PackageRoot 'resource/set/multiplayer/units/conquest') -Filter 'units_*_ww1.set'){if([IO.File]::ReadAllText($roster.FullName,$utf8)-match $assetPattern){throw "Existing recruitable asset $($s.Asset) in $($roster.Name)"}}
   if($u.Contains('"'+$id+'"') -or $t.Contains('"'+$id+'"')){throw "Duplicate $id"}
   $oldNodes=@(ReadNodes $t);$anchor=[regex]::Match($t,'(?m)^; --- 08 Support ---[^\r\n]*');if(!$anchor.Success){throw "Missing logistics insertion anchor $f"}
   $before=$t.Substring(0,$anchor.Index);$after=$t.Substring($anchor.Index);$cutY=([regex]::Matches($after,'\bposition\s+\d+\s+(\d+)')|%{[int]$_.Groups[1].Value}|Measure-Object -Minimum).Minimum
   $after=[regex]::Replace($after,'\bposition\s+(\d+)\s+(\d+)',{param($m)'position '+$m.Groups[1].Value+' '+([int]$m.Groups[2].Value+2)})
   $newNode='{"'+$id+'" requires "'+$s.Requires+'" costs '+$s.RP+' position '+$s.X+' '+$cutY+'}'
   $newTree=$before+"; --- V14 additional source-backed transport ---"+[Environment]::NewLine+$newNode+[Environment]::NewLine+[Environment]::NewLine+$after
   $newUnit='{"'+$id+'"'+[Environment]::NewLine+'    ("squad_vehicle" side('+$f+') period('+$s.Year+') min_stage('+$s.Stage+') max_stage(99) cw('+$s.CW+') cp('+$s.CP+') vehicle('+$s.Asset+') crew('+$s.Crew+':1))'+[Environment]::NewLine+'    {cost '+$s.Cost+'}'+[Environment]::NewLine+'}'
   $newUnits=$u.TrimEnd()+[Environment]::NewLine+[Environment]::NewLine+'; V14 additional native noncombat transport'+[Environment]::NewLine+$newUnit+[Environment]::NewLine
   $newNodes=@(ReadNodes $newTree);if($newNodes.Count-ne ($oldNodes.Count+1)){throw "Wrong tree size: $f"}
   $ids=@{};$xy=@{};foreach($n in $newNodes){$key=$n.Groups[1].Value;$pos=$n.Groups[4].Value+','+$n.Groups[5].Value;if($ids.ContainsKey($key)-or$xy.ContainsKey($pos)){throw "Duplicate node or position $key $pos"};$ids[$key]=$n;$xy[$pos]=$true}
   foreach($n in $oldNodes){$key=$n.Groups[1].Value;$new=$ids[$key];if(!$new-or$new.Groups[2].Value-ne$n.Groups[2].Value-or$new.Groups[3].Value-ne$n.Groups[3].Value){throw "Existing node or requirement or cost changed $key"}}
   $state=@{};function Visit($key){if(!$ids.ContainsKey($key)){throw "Missing dependency $key"};if($state[$key]-eq 1){throw "Cycle $key"};if($state[$key]-eq 2){return};$state[$key]=1;foreach($dep in $ids[$key].Groups[2].Value.Split(' ',[StringSplitOptions]::RemoveEmptyEntries)){Visit $dep};$state[$key]=2};foreach($k in $ids.Keys){Visit $k}
   if($s.Year-eq 1918 -and $ids['squad_berliet_con_eng_18(eng)'].Groups[2].Value -notmatch 'squad_berliet_con_can_18\(eng\)'){throw 'Late era anchor no longer valid'}
   if(([regex]::Matches($newUnits,'\{"'+[regex]::Escape($id)+'"')).Count-ne 1){throw "Cross-link failure $id"}
   Write-Text ('resource/'+$ur) $newUnits; Write-Text ('resource/'+$tr) $newTree
   $report+=[pscustomobject]@{ID=$id;Faction=$f;Year=$s.Year;Stage=$s.Stage;Asset=$s.Asset;Crew=$crew;ActorPrice=[int]$decl.Groups[1].Value;Cost=$s.Cost;CP=$s.CP;CW=$s.CW;RP=$s.RP;Role=$s.Role;OriginalDefinition=$defs[0].FullName;HistoricalEvidence=$s.Evidence;OldNodes=$oldNodes.Count;NewNodes=$newNodes.Count;SharedArtAndLocalization='V14 skirmish overlay'}
 }
 Write-Text 'validation.json' (([ordered]@{Added=$report;Count=$report.Count;Skipped='bef_car: generic upstream label, unverified model identity and likely anachronistic inherited art';Notes='All inherited nodes, costs and dependencies preserved; coordinates shifted only below logistics insertion. Exact noncombat entities, crew, prices, four icon states and models verified. V14 shared IDs use Skirmish locale and art outputs. No runtime test.'}|ConvertTo-Json -Depth 7))
}finally{$icons.Dispose();$veh.Dispose();$set.Dispose()}
