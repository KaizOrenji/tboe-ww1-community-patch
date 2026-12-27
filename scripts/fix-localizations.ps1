
param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$root=Join-Path $Mod 'localizations\default\interface\text'
$dest=Join-Path $Output 'localizations\default\interface\text'
$utf=[Text.UTF8Encoding]::new($false)
$files=@('dlg_ingame.pot','desc\desc_squad_tboe_aus.pot','desc\desc_squad_tboe_bel.pot','desc\set_breed_mp_aus_1916.pot','desc\set_breed_mp_bel_1918.pot','desc\set_breed_mp_fra_1914.pot','desc\set_breed_mp_fra_1915.pot','desc\set_breed_mp_fra_1916.pot','desc\set_breed_mp_fra_1918.pot','desc\set_breed_mp_ger_1914.pot','desc\set_breed_mp_ger_1915.pot','desc\set_breed_mp_ger_1916.pot','desc\set_breed_mp_ger_1918.pot','desc\set_breed_mp_rus_1914.pot','desc\set_breed_mp_rus_1915.pot','desc\set_breed_mp_rus_1916.pot','desc\set_breed_mp_rus_1917.pot','desc\set_breed_mp_srb_1916.pot','desc\set_vehicles_armored_car.pot','desc\set_vehicles_cannon.pot','desc\set_vehicles_tank.pot','mission\single\italy\1916_10_skirmish_7th_isonzo.pot')
$conflicts=@{'actionbar/engine_toggle'=0;'desc/squad/squad_debreczener_landwehrhusarenregiment_1_con_14(aus)'=1;'desc/squad/squad_engineer_2_bel_con_15(bel)'=0}
$years=@{'desc/human/mp/aus/1914/aus_bosn_jaeger_nco'='desc/human/mp/aus/1916/aus_bosn_jaeger_nco';'desc/human/mp/bel/1916/bel_cyclistes_ammo_chauchat'='desc/human/mp/bel/1918/bel_cyclistes_ammo_chauchat';'desc/human/mp/srb/1918/serb_rus_officer'='desc/human/mp/srb/1916/serb_rus_officer'}
$pattern='(?m)^msgctxt "([^"]+)"\r?\nmsgid "[^\r\n]*"\r?\nmsgstr "[^\r\n]*"(?:\r?\n)?'
$count=0;$conflictCount=0;$yearCount=0;$missionCount=0
foreach($f in $files){
 $p=Join-Path $root $f;$raw=[IO.File]::ReadAllText($p,$utf)
 $seen=@{};$seenKeys=@{}
 $raw=[regex]::Replace($raw,$pattern,[Text.RegularExpressions.MatchEvaluator]{
  param($m)
  $k=$m.Groups[1].Value;$canonical=$m.Value.TrimEnd()
  if($seen.ContainsKey($canonical)){$script:count++;return ''}
  $seen[$canonical]=$true
  $index=[int]$seenKeys[$k];$seenKeys[$k]=$index+1
  if($conflicts.ContainsKey($k) -and $conflicts[$k] -eq $index){$script:conflictCount++;return ''}
  if($f -like 'mission\*' -and $k.StartsWith('mission/single/04-usa/1944_10_skirmish_hurtgen_forest/')){$script:missionCount++;return ''}
  if($years.ContainsKey($k)){$script:yearCount++;return $m.Value.Replace($k,$years[$k])}
  return $m.Value
 })
 $target=Join-Path $dest $f;[IO.Directory]::CreateDirectory((Split-Path -Parent $target))|Out-Null;[IO.File]::WriteAllText($target,$raw,$utf)
}
"Removed exact duplicates: $count; corrected conflicting duplicated keys: $conflictCount; corrected years: $yearCount; removed unrelated mission keys: $missionCount"
# Native doctrine labels, generated from the same supported factions and eras.
foreach($language in @('default','fr')){
 $lines=[Collections.Generic.List[string]]::new()
 foreach($line in @('msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\n"','"Content-Transfer-Encoding: 8bit\n"')){$lines.Add($line)}
 foreach($era in 'early','mid','late'){foreach($f in 'aus','bel','bul','eng','fra','ger','ita','rus','srb','tur'){
  $key="mp/lobby/doctrine/"+$era+'_'+$f+'_allround'
  foreach($suffix in @('','#hint')){
   $en=if($suffix){'General-purpose WW1 roster.'}else{'All-round'}
   $fr=if($suffix){'Liste générale WW1.'}else{'Polyvalente'}
   $tr=if($language -eq 'fr'){$fr}else{''}
   $lines.Add('');$lines.Add('msgctxt "'+$key+$suffix+'"');$lines.Add('msgid "'+$en+'"');$lines.Add('msgstr "'+$tr+'"')
  }
 }}
 $ext=if($language -eq 'fr'){'po'}else{'pot'}
 $target=Join-Path $Output "localizations\$language\interface\text\doctrines_ww1polish.$ext"
 [IO.Directory]::CreateDirectory((Split-Path -Parent $target))|Out-Null
 [IO.File]::WriteAllLines($target,$lines,$utf)
}
