param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$PackageRoot,[Parameter(Mandatory=$true)][string]$ArtRoot,[Parameter(Mandatory=$true)][string]$IconBuilder,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object System.Text.UTF8Encoding($false)
$patch=Join-Path $OutputRoot 'patch';$resource=Join-Path $PackageRoot 'resource'
function Read($p){[IO.File]::ReadAllText($p,$utf8)}
function WritePatch($rel,$s){$f=Join-Path $patch $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null;[IO.File]::WriteAllText($f,$s,$utf8)}
function ReadZip($zip,$rel){$e=$zip.GetEntry($rel);if(!$e){throw "Missing $rel"};$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function ReadNodes($tree){[regex]::Matches($tree,'(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+(\d+)\s+position\s+(\d+)\s+(\d+)\}') }
$specs=@(
 [pscustomobject]@{ID='squad_ww1polish_pavesi_tolotti_a_con(ita)';Faction='ita';Year=1915;Stage=1;Asset='ww1polish_pavesi_tolotti_a';Crew='ita_moto';Role='Tractor';Cost=200;SkirmishCost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=0;Requires='squad_ww1polish_fiat18bl_con(ita)';Donor='austro_daimler_zugwagen_m12';DonorModel='daimler_truck';DonorID='squad_austro_daimler_zugwagen_m12_con_15(aus)';DonorFaction='aus';SkirmishGroup='supply1';Charge=60;Shared=$false;Periods=@(@('early',1915,'ita_moto'),@('mid',1916,'ita_moto'),@('late',1918,'ita_moto'))},
 [pscustomobject]@{ID='squad_ww1polish_packard_e_con(srb)';Faction='srb';Year=1918;Stage=48;Asset='ww1polish_packard_e';Crew='serb_artillery_ll_ban';Role='Cargo truck';Cost=200;SkirmishCost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=12;Requires='squad_wagon_army_transp3_con_18(srb)';Donor='berliet';DonorModel='berliet';DonorID='squad_berliet_con(fra)';DonorFaction='fra';SkirmishGroup='wheel1';Charge=90;Shared=$false;Periods=@(,@('late',1918,'serb_artillery_ll_ban'))},
 [pscustomobject]@{ID='squad_ww1polish_ottoman_daimler_con(tur)';Faction='tur';Year=1916;Stage=20;Asset='ww1polish_ottoman_daimler';Crew='tur_moto';Role='Cargo truck';Cost=200;SkirmishCost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=4;Requires='reinforcement_stage_3';Donor='berliet';DonorModel='berliet';DonorID='squad_berliet_con(fra)';DonorFaction='fra';SkirmishGroup='wheel1';Charge=90;Shared=$false;Periods=@(@('mid',1916,'tur_moto'),@('late',1918,'tur_moto'))},
 [pscustomobject]@{ID='squad_ww1polish_opel_truck_con(bul)';Faction='bul';Year=1915;Stage=1;Asset='opel1912';Crew='bul_motor_crew';Role='Cargo truck';Cost=1000;SkirmishCost=835;CP=2;SkirmishCP=4;CW=2;RP=1;X=0;Requires='horse_wild_support_bul';Donor='opel1912';DonorModel='opel1912';DonorID='squad_opel1912_15(ger)';DonorFaction='ger';SkirmishGroup='wheel1';Charge=90;Shared=$true;Periods=@(@('early',1915,'bul_motor_crew'),@('mid',1916,'bul_motor_crew'),@('late',1918,'bul_motor_crew'))}
)
$locale=[ordered]@{
 default=@('Pavesi-Tolotti Tipo A tractor','Packard Model E cargo truck','Daimler lorry (Ottoman)','Opel cargo truck');
 fr=@('Pavesi-Tolotti Tipo A - tracteur','Packard Model E - camion de transport','Daimler - camion ottoman','Opel - camion de transport');
 de=@('Pavesi-Tolotti Tipo A - Zugmaschine','Packard Model E - Lastwagen','Daimler - osmanischer Lastwagen','Opel - Lastwagen');
 es=@('Pavesi-Tolotti Tipo A - tractor','Packard Model E - camión de carga','Daimler - camión otomano','Opel - camión de carga');
 it=@('Pavesi-Tolotti Tipo A - trattore','Packard Model E - autocarro','Daimler - autocarro ottomano','Opel - autocarro');
 pl=@('Pavesi-Tolotti Tipo A - ciągnik','Packard Model E - ciężarówka','Daimler - ciężarówka osmańska','Opel - ciężarówka');
 ru=@('Pavesi-Tolotti Tipo A — тягач','Packard Model E — грузовик','Daimler — османский грузовик','Opel — грузовик');
 ua=@('Pavesi-Tolotti Tipo A — тягач','Packard Model E — вантажівка','Daimler — османська вантажівка','Opel — вантажівка');
 tr=@('Pavesi-Tolotti Tipo A - çekici','Packard Model E - yük kamyonu','Daimler - Osmanlı yük kamyonu','Opel - yük kamyonu');
 ch=@('Pavesi-Tolotti Tipo A 牵引车','Packard Model E 货车','Daimler 奥斯曼货车','Opel 货车')
}
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/set.pak'))
$veh=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'))
$validation=@();$skirm=@();$restored=@()
try{
 foreach($s in $specs){
  $asset=$s.Asset
  $nativeFolder='Vehicles/-truck/'+$s.Donor
  $sourceDef=ReadZip $veh ($nativeFolder+'/'+$s.Donor+'.def')
  if($s.Shared){
    if(!$veh.GetEntry($nativeFolder+'/'+$s.DonorModel+'.mdl')-or$sourceDef -match 'properties/resupply\.inc'){throw "Missing exact shared transport $asset"}
    # Do not copy or alter existing Opel asset or entity localization. Only new faction purchase card.
  }else{
    $src=Join-Path $ArtRoot ('final/'+$asset);$defPath=Join-Path $src ($asset+'.def');$modelPath=Join-Path $src ($asset+'.mdl')
    if(!(Test-Path $defPath)-or!(Test-Path $modelPath)){throw "Missing native model $asset"}
    $native=Read $defPath
    if($native.Replace($asset+'.mdl',$s.DonorModel+'.mdl')-cne $sourceDef -or $native -match 'properties/resupply\.inc'){throw "Unexpected changed nonvisual role $asset"}
    $mdlE=$veh.GetEntry($nativeFolder+'/'+$s.DonorModel+'.mdl');$stream=$mdlE.Open();$sha=[Security.Cryptography.SHA256]::Create();try{$origHash=[Convert]::ToHexString($sha.ComputeHash($stream));if((Get-FileHash $modelPath -Algorithm SHA256).Hash-ne$origHash){throw "Game rig changed $asset"}}finally{$sha.Dispose();$stream.Dispose()}
  }
  # Verify purchase and research values against the currently effective exact known donor entry.
  $d=$s.DonorFaction;$dr=Read (Join-Path $resource ('set/multiplayer/units/conquest/units_'+$d+'_ww1.set'))
  $rx='(?s)\{"'+[regex]::Escape($s.DonorID)+'"\s+(\("squad_vehicle"[^\r\n]*)\s+\{cost\s+(\d+)\}'
  $m=[regex]::Match($dr,$rx);if(!$m.Success-or[int]$m.Groups[2].Value-ne$s.Cost-or$m.Groups[1].Value-notmatch ('cw\('+$s.CW+'\)\s+cp\('+$s.CP+'\)')){throw "Donor Conquest purchase no longer matches $asset"}
  $dt=Read (Join-Path $resource "set/dynamic_campaign/unit_research_$d.set");$dn=@(ReadNodes $dt)|Where-Object {$_.Groups[1].Value-eq$s.DonorID};if($dn.Count-ne1-or[int]$dn[0].Groups[3].Value-ne$s.RP){throw "Donor research price mismatch"}
  $ds=Read (Join-Path $resource ('set/multiplayer/units/ww1_skirmish/early/units_'+$d+'.set'))
  $dm=[regex]::Match($ds,'(?ms)^\{"'+[regex]::Escape($s.DonorID)+'"\s.*?^\}')
  if(!$dm.Success-or$dm.Value-notmatch ('\{cost\s+'+$s.SkirmishCost+'\}')-or$dm.Value-notmatch ('\{cp\s+'+$s.SkirmishCP+'\}')-or$dm.Value-notmatch ('\{cw\s+'+$s.CW+'\}')-or$dm.Value-notmatch ('\{interval\s+'+$s.Charge+'\}')){throw "Donor skirmish purchase mismatch"}
  if(!$s.Shared){
    $dest=Join-Path $patch ('resource/entity/-WW1/Vehicles/-truck/'+$asset);[IO.Directory]::CreateDirectory($dest)|Out-Null
    foreach($file in Get-ChildItem -LiteralPath $src -Recurse -File){$rel=$file.FullName.Substring($src.Length).TrimStart('\','/');$dst=Join-Path $dest $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))|Out-Null;[IO.File]::Copy($file.FullName,$dst,$true)}
  }
  $artIds=if($s.Shared){@($s.ID)}else{@($asset,$s.ID)}
  & $IconBuilder -RenderPath (Join-Path $ArtRoot ($asset+'-front.png')) -Ids $artIds -OutputResource (Join-Path $patch 'resource')
  if(!$?){throw "Icon build failed $asset"}
  foreach($p in $s.Periods){$skirm+=[pscustomobject]@{ID=$s.ID;Asset=$asset;Faction=$s.Faction;Era=$p[0];Year=[int]$p[1];Crew=$p[2];Role=$s.Role;Group=$s.SkirmishGroup;Cost=$s.SkirmishCost;CP=$s.SkirmishCP;CW=$s.CW;Charge=$s.Charge}}
 }
 foreach($g in ($specs|Group-Object Faction)){
  $f=$g.Name;$ur='set/multiplayer/units/conquest/units_'+$f+'_ww1.set';$tr="set/dynamic_campaign/unit_research_$f.set"
  $u=Read (Join-Path $resource $ur);$t=Read (Join-Path $resource $tr);$infRel='set/multiplayer/units/conquest/inf_'+$f+'_ww1.set';$infPath=Join-Path $resource $infRel;$inf=if(Test-Path $infPath){Read $infPath}else{ReadZip $set $infRel}
  $oldNodes=@(ReadNodes $t);$anchor=[regex]::Match($t,'(?m)^; --- 08 Support ---[^\r\n]*');if(!$anchor.Success){throw "Missing logistics insertion anchor $f"}
  $before=$t.Substring(0,$anchor.Index);$after=$t.Substring($anchor.Index);$cutY=([regex]::Matches($after,'\bposition\s+\d+\s+(\d+)')|%{[int]$_.Groups[1].Value}|Measure-Object -Minimum).Minimum
  $after=[regex]::Replace($after,'\bposition\s+(\d+)\s+(\d+)',{param($m)'position '+$m.Groups[1].Value+' '+([int]$m.Groups[2].Value+2)})
  $addNodes=@('; --- V18 new historically inspired visual logistics ---');$newUnits=$u
  foreach($s in $g.Group){
   $crew="mp/$f/$($s.Year)/$($s.Crew)";if(!$set.GetEntry("set/breed/$crew.set")-or !$inf.Contains('"'+$crew+'"')){throw "Missing Conquest actor $crew"}
   if($u.Contains('"'+$s.ID+'"')-or$t.Contains('"'+$s.ID+'"')-or$u.Contains('vehicle('+$s.Asset+')')){throw "Duplicate native asset/id $($s.ID)"}
   $addNodes+=('{"'+$s.ID+'" requires "'+$s.Requires+'" costs '+$s.RP+' position '+$s.X+' '+$cutY+'}')
   $lines=@(('{"'+$s.ID+'"'),('  ("squad_vehicle" side('+$f+') period('+$s.Year+') min_stage('+$s.Stage+') max_stage(99) cw('+$s.CW+') cp('+$s.CP+') vehicle('+$s.Asset+') crew('+$s.Crew+':1))'),('  {cost '+$s.Cost+'}'),'}')
   $newUnits+=[Environment]::NewLine+($lines -join [Environment]::NewLine)+[Environment]::NewLine
  }
  $newTree=$before+($addNodes -join [Environment]::NewLine)+[Environment]::NewLine+[Environment]::NewLine+$after
  $nodes=@(ReadNodes $newTree);if($nodes.Count-ne ($oldNodes.Count+$g.Count)){throw "Wrong tree size: $f"}
  $ids=@{};$xy=@{};foreach($n in $nodes){$key=$n.Groups[1].Value;$pos=$n.Groups[4].Value+','+$n.Groups[5].Value;if($ids.ContainsKey($key)-or$xy.ContainsKey($pos)){throw "Duplicate node or position $key $pos"};$ids[$key]=$n;$xy[$pos]=$true}
  foreach($n in $oldNodes){$key=$n.Groups[1].Value;$new=$ids[$key];if(!$new-or$new.Groups[2].Value-ne$n.Groups[2].Value-or$new.Groups[3].Value-ne$n.Groups[3].Value){throw "Inherited node or requirement or cost changed $key"}}
  $state=@{};function Visit($key){if(!$ids.ContainsKey($key)){throw "Missing dependency $key"};if($state[$key]-eq 1){throw "Cycle $key"};if($state[$key]-eq 2){return};$state[$key]=1;foreach($dep in $ids[$key].Groups[2].Value.Split(' ',[StringSplitOptions]::RemoveEmptyEntries)){Visit $dep};$state[$key]=2};foreach($k in $ids.Keys){Visit $k}
  if(!$newUnits.StartsWith($u,[StringComparison]::Ordinal)){throw 'Original roster unexpectedly changed'}
  WritePatch ('resource/'+$ur) $newUnits;WritePatch ('resource/'+$tr) $newTree
  $validation+=[pscustomobject]@{Faction=$f;PreviousNodes=$oldNodes.Count;NewNodes=$nodes.Count;NodeValidation='all inherited requirements/costs identical, unique positions, DAG'}
 }
 foreach($g in ($skirm|Group-Object Faction,Era)){
  $s0=$g.Group[0];$side=$s0.Faction;$era=$s0.Era;$base="set/multiplayer/units/ww1_skirmish/$era";$ur="$base/units_$side.set";$ir="$base/inf_$side.set";$lr="script/multiplayer/units/$side/$era.$side.lua"
  $u0=Read (Join-Path $resource $ur);$i0=Read (Join-Path $resource $ir);$l0=Read (Join-Path $resource $lr);$u=$u0;$ai=@();$iNew=$i0
  foreach($s in $g.Group){
   $crew="mp/$side/$($s.Year)/$($s.Crew)";$id=$s.ID
   if(!$set.GetEntry("set/breed/$crew.set")){throw "Missing exact era crew asset $crew"}
   if(!$i0.Contains('"'+$crew+'"')){
    $conRel='set/multiplayer/units/conquest/inf_'+$side+'_ww1.set';$conPath=Join-Path $resource $conRel
    $con=if(Test-Path $conPath){Read $conPath}else{ReadZip $set $conRel}
    $mActor=[regex]::Match($con,'(?m)^\{"'+[regex]::Escape($crew)+'"[^\r\n]*\bcost\((\d+)\)')
    if(!$mActor.Success){throw "Missing exact source price in Conquest for $crew"}
    $actorCost=[int]$mActor.Groups[1].Value
    if(!$iNew.Contains('"'+$crew+'"')){
     $score=($actorCost/20.0).ToString('0.##',[Globalization.CultureInfo]::InvariantCulture)
     $iNew+=[Environment]::NewLine+'{"'+$crew+'" {basic} {breed} {tags "'+$era+' '+$side+' infantry man"} {cp 2} {cw 0.5} {cost '+$actorCost+'} {score '+$score+'}}'+[Environment]::NewLine
     $restored+=[pscustomobject]@{Breed=$crew;SourceCost=$actorCost;Era=$era}
    }
   }
   if($u.Contains('"'+$id+'"')-or$u.Contains('{content "'+$s.Asset+' ')){throw "Existing duplicate asset $id $era"}
   # Native tractor uses transport role, not supply/refill since no resupply property.
   $lines=@(('{"'+$id+'"'),('  {charge {delay 0} {interval '+$s.Charge+'}}'),('  {content "'+$s.Asset+' ( '+$crew+':1 )"}'),('  {tags "all '+$side+' '+$era+' vehicle"}'),('  {group "'+$s.Group+'"} {button "vehicles"}'),('  {level 1} {cost '+$s.Cost+'} {squad_cost_factor 1} {round_multiple 5.0}'),('  {cp '+$s.CP+'} {cw '+$s.CW+'}'),'}')
   $u+=[Environment]::NewLine+($lines -join [Environment]::NewLine)+[Environment]::NewLine
   $ai+=('    { priority = 1.0, type = { "Class2", "Vehicle", "Unarmed", "Transport" }, unit = "'+$id+'" },')
  }
  $m=[regex]::Matches($l0,'(?m)^  \} \}\s*$');if($m.Count-ne1){throw "AI closure missing $side/$era"}
  $insert=($ai -join [Environment]::NewLine)+[Environment]::NewLine;$idx=$m[0].Index;$l=$l0.Insert($idx,$insert)
  if(!$u.StartsWith($u0,[StringComparison]::Ordinal)-or$l.Remove($idx,$insert.Length)-cne$l0){throw "Inherited skirmish content changed"}
  WritePatch ('resource/'+$ur) $u;WritePatch ('resource/'+$lr) $l; if($iNew -cne $i0){WritePatch ('resource/'+$ir) $iNew}
 }
 foreach($lang in $locale.Keys){
  $lines=@('msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\n"','')
  for($j=0;$j-lt$specs.Count;$j++){
   $s=$specs[$j];$en=$locale.default[$j];$loc=if($lang-eq'default'){''}else{$locale[$lang][$j]}
   $ctxs=if($s.Shared){@('desc/squad/'+$s.ID)}else{@(('desc/entity/'+$s.Asset),('desc/squad/'+$s.ID))};foreach($ctx in $ctxs){
    $existing=Join-Path $PackageRoot ('localizations/'+$lang);if(Test-Path $existing){if(Get-ChildItem $existing -Recurse -File|Select-String -SimpleMatch ('msgctxt "'+$ctx+'"')|Select-Object -First 1){throw "Locale context collision $lang/$ctx"}}
    $lines+=('msgctxt "'+$ctx+'"'),('msgid "'+$en+'"'),('msgstr "'+$loc+'"'),''
   }
  }
  $ext=if($lang-eq'default'){'pot'}else{'po'};WritePatch ("localizations/$lang/interface/text/desc/desc_ww1polish_logistics_v18.$ext") ($lines -join [Environment]::NewLine)
 }
 $skirm|Export-Csv (Join-Path $OutputRoot 'manifest.csv') -NoTypeInformation -Encoding utf8
 $report=[ordered]@{UniqueIds=4;ConquestEntries=4;SkirmishEntries=$skirm.Count;LocaleCount=$locale.Count;Nodes=$validation;DonorPurchaseVerified=$true;NativeModelRigsVerified=$true;RenderedArtIds=7;TgaFrames=84;RestoredCrewDeclarations=$restored;Notes='No real supply/replenishment mechanisms added. Exact donor purchase/crew native game values. All models original visual approximations using unchanged donor rig and noncombat behavior; transport classification for AI (Pavesi appears in support vehicle group). No game runtime test.'}
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'validation.json'),($report|ConvertTo-Json -Depth 7),$utf8)
}finally{$set.Dispose();$veh.Dispose()}
