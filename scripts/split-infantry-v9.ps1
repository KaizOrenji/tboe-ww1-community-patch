
param([Parameter(Mandatory)][string]$SkirmishResource,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$root=Join-Path $SkirmishResource 'set\multiplayer\units\ww1_skirmish'
$groups=@{
 aus=@('IMP','REG','LEG');bel=@('LINE','GUARD','SPEC');bul=@('LINE','AUX','ELITE');eng=@('HOME','DOM','IND');fra=@('NAT','COL','EXP');ger=@('LINE','RES','SPEC');ita=@('LINE','ELITE','SPEC');rus=@('RUS','BALT','LEG');srb=@('SERB','ALLY','SPEC');tur=@('CORE','REG','SPEC')
}
function Get-Tab([string]$side,[string]$id,[string]$content,[string]$g){
 $n=$id.ToLowerInvariant()
 switch($side){
 'aus' {
  if($n -match 'polish_legion|ukrainian_legion'){return 2}
  if($n -match 'budapest|debrec|hungar|bosn|dalmat|bohm|prague|tirol|steir|boroevich|siidwest'){return 1}
  return 0
 }
 'bel' {
  if($n -match 'garde_civique|fortress|gendarm'){return 1}
  if($n -match 'chasseurs_a_cheval|carabin|cyclist|lancier|guide|berliet'){return 2}
  return 0
 }
 'bul' {
  if($n -match 'reserv|_11th_' -or $content -match 'mace_volunteer'){return 1}
  if($n -match 'border|cavalry|dragoon|gendarm|life_guard|lmg|23rd_shipka' -or $g -match 'squad_[34]' -or $content -match 'bul_sturm'){return 2}
  return 0
 }
 'eng' {
  if($n -match '(?:^|_)can(?:_|$)|anzac|(?:^|_)an_(?:2nd_)?reg|berliet_con_can'){return 1}
  if($n -match 'baluch|gurkha|^squad_ind_|jemadar|punjabi|sepoy'){return 2}
  return 0
 }
 'fra' {
  if($n -match 'morocco|spahis|zouave|algeri|tunisi|senegal|tirailleur'){return 1}
  if($n -match 'rus_volunteer|harlem_hellfighter|ref_regiment'){return 2}
  return 0
 }
 'ger' {
  if($n -match 'landwehr|landsturm|ersatz|reserv'){return 1}
  if($n -match 'jager|stormtrooper|rohr|garde|kurassier|uhlan|dragoon|hussar|pionier|radfahr|scooter|finnish|tatar'){return 2}
  return 0
 }
 'ita' {
  if($n -match 'alpini|bersaglieri'){return 1}
  if($n -match 'cavalleria|carabinieri|militia|czech'){return 2}
  return 0
 }
 'rus' {
  if($n -match 'carpatho|czecho|polish|lublin|pulawski'){return 2}
  if($n -match 'daugavgrivas|riga|kurzeme|vidzeme'){return 1}
  return 0
 }
 'srb' {
  if($n -match 'montenegr|lovchenskaya|plevlyanskaya|ref_reg'){return 1}
  if($n -match 'chetnik|gendarmerie|hercegovin|old_serbia|cavalry'){return 2}
  return 0
 }
 'tur' {
  if($n -match 'albanian|arab|asian_kazan|hejaz|kurdish|lebanese|dervish'){return 1}
  if($n -match 'guards|yildirim|jandarma|cavalry|turkish_infantry_mg'){return 2}
  return 0
 }
 default {throw "Unknown faction $side"}
 }
}
$pat='(?ms)^\{"([^"]+)"\s*\{charge.*?\{content "([^"]+)"\}.*?\{group "([^"]+)"\}\s*\{button "inf1"\}.*?^\}'
$report=[Collections.Generic.List[object]]::new();$files=[Collections.Generic.List[object]]::new();$tabs=@('inf1','inf1b','inf1c');[IO.Directory]::CreateDirectory($Output)|Out-Null
foreach($f in Get-ChildItem $root -Recurse -Filter 'units_*.set' | Sort-Object FullName){
 $side=$f.BaseName.Substring(6);$phase=$f.Directory.Name;$counts=@(0,0,0);$raw=[IO.File]::ReadAllText($f.FullName)
 foreach($m in [regex]::Matches($raw,$pat)){
  $tab=Get-Tab $side $m.Groups[1].Value $m.Groups[2].Value $m.Groups[3].Value
  $counts[$tab]++;$report.Add([pscustomobject]@{Side=$side;Era=$phase;Id=$m.Groups[1].Value;Tab=$tab;Label=$groups[$side][$tab];Button=$tabs[$tab]})
 }
 if($counts -contains 0){throw "Empty category for $side $phase"}
 $new=[regex]::Replace($raw,$pat,[Text.RegularExpressions.MatchEvaluator]{param($m)
   $tab=Get-Tab $side $m.Groups[1].Value $m.Groups[2].Value $m.Groups[3].Value
   $m.Value.Replace('{button "inf1"}',('{button "'+$tabs[$tab]+'"}'))
 })
 # The only legal change is repartitioning the original inf1 button into three tabs.
 if(($new -replace '\{button "inf1[bc]"\}','{button "inf1"}') -cne $raw){throw "Unintended roster modifications: $($f.Name)"}
 $rel=$f.FullName.Substring($SkirmishResource.Length+1);$dst=Join-Path $Output ('patch\resource\'+$rel);[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null
 [IO.File]::WriteAllText($dst,$new,[Text.UTF8Encoding]::new($false))
 $files.Add([pscustomobject]@{Side=$side;Era=$phase;Counts=$counts;Changed=($counts[1]+$counts[2]);IdenticalExceptButton=$true})
 "$side $phase : $($counts -join '/')"
}
$report | Export-Csv (Join-Path $Output 'tab-manifest.csv') -NoTypeInformation
$files|ConvertTo-Json -Depth 3|Set-Content (Join-Path $Output 'validation.json')
if($files.Count -ne 30){throw "Expected 30 faction/era rosters, got $($files.Count)"}
$unstable=@($report|Group-Object Side,Id|Where {@($_.Group.Tab|Select-Object -Unique).Count -gt 1})
if($unstable.Count){throw "$($unstable.Count) cross-era inconsistent unit classifications"}
"Validated $($files.Count) rosters, $($report.Count) infantry entries, all categories nonempty, 0 unstable classifications."