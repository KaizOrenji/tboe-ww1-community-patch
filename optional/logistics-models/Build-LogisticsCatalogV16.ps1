param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$PackageRoot,[Parameter(Mandatory=$true)][string]$ArtRoot,[Parameter(Mandatory=$true)][string]$IconBuilder,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object System.Text.UTF8Encoding($false)
$patch=Join-Path $OutputRoot 'patch';$resource=Join-Path $PackageRoot 'resource'
function Read($p){[IO.File]::ReadAllText($p,$utf8)}
function WritePatch($rel,$s){$f=Join-Path $patch $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null;[IO.File]::WriteAllText($f,$s,$utf8)}
function ReadZip($zip,$rel){$e=$zip.GetEntry($rel);if(!$e){throw "Missing $rel"};$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function ReadNodes($tree){[regex]::Matches($tree,'(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+(\d+)\s+position\s+(\d+)\s+(\d+)\}') }
$specs=@(
 [pscustomobject]@{ID='squad_ww1polish_fiat18bl_con(ita)';Faction='ita';Year=1915;Stage=1;Asset='ww1polish_fiat18bl';Crew='ita_moto';Role='Covered cargo truck';Cost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=0;Requires='fiat15';Donor='berliet';DonorModel='berliet';DonorID='squad_berliet_con(fra)';DonorFaction='fra';SkirmishGroup='wheel1';Charge=90;Periods=@(@('early',1915,'ita_moto'),@('mid',1916,'ita_moto'),@('late',1918,'ita_moto'))},
 [pscustomobject]@{ID='squad_ww1polish_latil_tar_con(fra)';Faction='fra';Year=1914;Stage=1;Asset='ww1polish_latil_tar';Crew='fra_motor_crew';Role='Tractor';Cost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=0;Requires='squad_berliet_con(fra)';Donor='austro_daimler_zugwagen_m12';DonorModel='daimler_truck';DonorID='squad_austro_daimler_zugwagen_m12_con_15(aus)';DonorFaction='aus';SkirmishGroup='supply1';Charge=60;Periods=@(@('early',1915,'fra_motor_crew'),@('mid',1916,'fra_taxi'),@('late',1918,'fra_taxi'))},
 [pscustomobject]@{ID='squad_ww1polish_peugeot1525_con(fra)';Faction='fra';Year=1918;Stage=48;Asset='ww1polish_peugeot1525';Crew='fra_taxi';Role='Open cargo truck';Cost=200;CP=2;SkirmishCP=4;CW=2;RP=0;X=12;Requires='squad_berliet_con_fra_18(fra)';Donor='berliet';DonorModel='berliet';DonorID='squad_berliet_con(fra)';DonorFaction='fra';SkirmishGroup='wheel1';Charge=90;Periods=@(,@('late',1918,'fra_taxi'))}
)
$locale=[ordered]@{
 default=@('Fiat 18BL covered cargo truck','Latil TAR tractor','Peugeot 1525 open cargo truck');
 fr=@('Fiat 18BL - camion bâché','Latil TAR - tracteur','Peugeot 1525 - camion à plateau ouvert');
 de=@('Fiat 18BL - Planenlastwagen','Latil TAR - Zugmaschine','Peugeot 1525 - offener Lastwagen');
 es=@('Fiat 18BL - camión entoldado','Latil TAR - tractor','Peugeot 1525 - camión de carga abierta');
 it=@('Fiat 18BL - autocarro telonato','Latil TAR - trattore','Peugeot 1525 - autocarro a cassone aperto');
 pl=@('Fiat 18BL - ciężarówka z plandeką','Latil TAR - ciągnik','Peugeot 1525 - ciężarówka z otwartą skrzynią');
 ru=@('Fiat 18BL — тентованный грузовик','Latil TAR — тягач','Peugeot 1525 — бортовой грузовик');
 ua=@('Fiat 18BL — тентована вантажівка','Latil TAR — тягач','Peugeot 1525 — бортова вантажівка');
 tr=@('Fiat 18BL - tenteli yük kamyonu','Latil TAR - çekici','Peugeot 1525 - açık kasalı yük kamyonu');
 ch=@('Fiat 18BL 篷布货车','Latil TAR 牵引车','Peugeot 1525 敞篷货车')
}
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/set.pak'))
$veh=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'))
$validation=@();$skirm=@()
try{
 foreach($s in $specs){
  $asset=$s.Asset;$src=Join-Path $ArtRoot ('final/'+$asset);$defPath=Join-Path $src ($asset+'.def');$modelPath=Join-Path $src ($asset+'.mdl')
  if(!(Test-Path $defPath)-or!(Test-Path $modelPath)){throw "Missing native model $asset"}
  $nativeFolder='Vehicles/-truck/'+$s.Donor
  $sourceDef=ReadZip $veh ($nativeFolder+'/'+$s.Donor+'.def')
  $native=Read $defPath
  if($native.Replace($asset+'.mdl',$s.DonorModel+'.mdl')-cne $sourceDef -or $native -match 'properties/resupply\.inc'){throw "Unexpected changed nonvisual role $asset"}
  $mdlE=$veh.GetEntry($nativeFolder+'/'+$s.DonorModel+'.mdl');$stream=$mdlE.Open();$sha=[Security.Cryptography.SHA256]::Create();try{$origHash=[Convert]::ToHexString($sha.ComputeHash($stream));if((Get-FileHash $modelPath -Algorithm SHA256).Hash-ne$origHash){throw "Game rig changed $asset"}}finally{$sha.Dispose();$stream.Dispose()}
  # Verify purchase and research values against the currently effective exact known donor entry.
  $d=$s.DonorFaction;$dr=Read (Join-Path $resource ('set/multiplayer/units/conquest/units_'+$d+'_ww1.set'))
  $rx='(?s)\{"'+[regex]::Escape($s.DonorID)+'"\s+(\("squad_vehicle"[^\r\n]*)\s+\{cost\s+(\d+)\}'
  $m=[regex]::Match($dr,$rx);if(!$m.Success-or[int]$m.Groups[2].Value-ne$s.Cost-or$m.Groups[1].Value-notmatch ('cw\('+$s.CW+'\)\s+cp\('+$s.CP+'\)')){throw "Donor Conquest purchase no longer matches $asset"}
  $dt=Read (Join-Path $resource "set/dynamic_campaign/unit_research_$d.set");$dn=@(ReadNodes $dt)|Where-Object {$_.Groups[1].Value-eq$s.DonorID};if($dn.Count-ne1-or[int]$dn[0].Groups[3].Value-ne$s.RP){throw "Donor research price mismatch"}
  $ds=Read (Join-Path $resource ('set/multiplayer/units/ww1_skirmish/early/units_'+$d+'.set'))
  $dm=[regex]::Match($ds,'(?ms)^\{"'+[regex]::Escape($s.DonorID)+'"\s.*?^\}')
  if(!$dm.Success-or$dm.Value-notmatch ('\{cost\s+'+$s.Cost+'\}')-or$dm.Value-notmatch ('\{cp\s+'+$s.SkirmishCP+'\}')-or$dm.Value-notmatch ('\{cw\s+'+$s.CW+'\}')-or$dm.Value-notmatch ('\{interval\s+'+$s.Charge+'\}')){throw "Donor skirmish purchase mismatch"}
  $dest=Join-Path $patch ('resource/entity/-WW1/Vehicles/-truck/'+$asset);[IO.Directory]::CreateDirectory($dest)|Out-Null
  foreach($file in Get-ChildItem -LiteralPath $src -Recurse -File){$rel=$file.FullName.Substring($src.Length).TrimStart('\','/');$dst=Join-Path $dest $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))|Out-Null;[IO.File]::Copy($file.FullName,$dst,$true)}
  # Rendered art from this exact model, both squad and entity keys.
  & $IconBuilder -RenderPath (Join-Path $ArtRoot ($asset+'-front.png')) -Ids @($asset,$s.ID) -OutputResource (Join-Path $patch 'resource')
  if(!$?){throw "Icon build failed $asset"}
  foreach($p in $s.Periods){$skirm+=[pscustomobject]@{ID=$s.ID;Asset=$asset;Faction=$s.Faction;Era=$p[0];Year=[int]$p[1];Crew=$p[2];Role=$s.Role;Group=$s.SkirmishGroup;Cost=$s.Cost;CP=$s.SkirmishCP;CW=$s.CW;Charge=$s.Charge}}
 }
 foreach($g in ($specs|Group-Object Faction)){
  $f=$g.Name;$ur='set/multiplayer/units/conquest/units_'+$f+'_ww1.set';$tr="set/dynamic_campaign/unit_research_$f.set"
  $u=Read (Join-Path $resource $ur);$t=Read (Join-Path $resource $tr);$inf=Read (Join-Path $resource ('set/multiplayer/units/conquest/inf_'+$f+'_ww1.set'))
  $oldNodes=@(ReadNodes $t);$anchor=[regex]::Match($t,'(?m)^; --- 08 Support ---[^\r\n]*');if(!$anchor.Success){throw "Missing logistics insertion anchor $f"}
  $before=$t.Substring(0,$anchor.Index);$after=$t.Substring($anchor.Index);$cutY=([regex]::Matches($after,'\bposition\s+\d+\s+(\d+)')|%{[int]$_.Groups[1].Value}|Measure-Object -Minimum).Minimum
  $after=[regex]::Replace($after,'\bposition\s+(\d+)\s+(\d+)',{param($m)'position '+$m.Groups[1].Value+' '+([int]$m.Groups[2].Value+2)})
  $addNodes=@('; --- V16 new historically inspired visual logistics ---');$newUnits=$u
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
  $u0=Read (Join-Path $resource $ur);$i0=Read (Join-Path $resource $ir);$l0=Read (Join-Path $resource $lr);$u=$u0;$ai=@()
  foreach($s in $g.Group){
   $crew="mp/$side/$($s.Year)/$($s.Crew)";$id=$s.ID
   if(!$set.GetEntry("set/breed/$crew.set")-or !$i0.Contains('"'+$crew+'"')){throw "Missing era crew $crew"}
   if($u.Contains('"'+$id+'"')-or$u.Contains('{content "'+$s.Asset+' ')){throw "Existing duplicate asset $id $era"}
   # Native tractor uses transport role, not supply/refill since no resupply property.
   $lines=@(('{"'+$id+'"'),('  {charge {delay 0} {interval '+$s.Charge+'}}'),('  {content "'+$s.Asset+' ( '+$crew+':1 )"}'),('  {tags "all '+$side+' '+$era+' vehicle"}'),('  {group "'+$s.Group+'"} {button "vehicles"}'),('  {level 1} {cost '+$s.Cost+'} {squad_cost_factor 1} {round_multiple 5.0}'),('  {cp '+$s.CP+'} {cw '+$s.CW+'}'),'}')
   $u+=[Environment]::NewLine+($lines -join [Environment]::NewLine)+[Environment]::NewLine
   $ai+=('    { priority = 1.0, type = { "Class2", "Vehicle", "Unarmed", "Transport" }, unit = "'+$id+'" },')
  }
  $m=[regex]::Matches($l0,'(?m)^  \} \}\s*$');if($m.Count-ne1){throw "AI closure missing $side/$era"}
  $insert=($ai -join [Environment]::NewLine)+[Environment]::NewLine;$idx=$m[0].Index;$l=$l0.Insert($idx,$insert)
  if(!$u.StartsWith($u0,[StringComparison]::Ordinal)-or$l.Remove($idx,$insert.Length)-cne$l0){throw "Inherited skirmish content changed"}
  WritePatch ('resource/'+$ur) $u;WritePatch ('resource/'+$lr) $l
 }
 foreach($lang in $locale.Keys){
  $lines=@('msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\n"','')
  for($j=0;$j-lt$specs.Count;$j++){
   $s=$specs[$j];$en=$locale.default[$j];$loc=if($lang-eq'default'){''}else{$locale[$lang][$j]}
   foreach($ctx in @(('desc/entity/'+$s.Asset),('desc/squad/'+$s.ID))){
    $existing=Join-Path $PackageRoot ('localizations/'+$lang);if(Test-Path $existing){if(Get-ChildItem $existing -Recurse -File|Select-String -SimpleMatch ('msgctxt "'+$ctx+'"')|Select-Object -First 1){throw "Locale context collision $lang/$ctx"}}
    $lines+=('msgctxt "'+$ctx+'"'),('msgid "'+$en+'"'),('msgstr "'+$loc+'"'),''
   }
  }
  $ext=if($lang-eq'default'){'pot'}else{'po'};WritePatch ("localizations/$lang/interface/text/desc/desc_ww1polish_logistics_v16.$ext") ($lines -join [Environment]::NewLine)
 }
 $skirm|Export-Csv (Join-Path $OutputRoot 'manifest.csv') -NoTypeInformation -Encoding utf8
 $report=[ordered]@{UniqueIds=3;ConquestEntries=3;SkirmishEntries=$skirm.Count;LocaleCount=$locale.Count;Nodes=$validation;DonorPurchaseVerified=$true;NativeModelRigsVerified=$true;RenderedArtIds=6;TgaFrames=72;Notes='No real supply/replenishment mechanisms added. Exact donor purchase/crew native game values. All models original visual approximations using unchanged donor rig and noncombat behavior; transport classification for AI (Latil appears in support vehicle group). No game runtime test.'}
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'validation.json'),($report|ConvertTo-Json -Depth 7),$utf8)
}finally{$set.Dispose();$veh.Dispose()}
