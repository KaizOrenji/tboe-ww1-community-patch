param([Parameter(Mandatory=$true)][string]$InputPackage, [Parameter(Mandatory=$true)][string]$OutputOverlay)
$ErrorActionPreference='Stop'
$utf8=[Text.UTF8Encoding]::new($false)
$years=@(1915,1916,1918)
$eras=@('early','mid','late')
$maxStages=@(24,47,99)
function Read-Input([string]$rel){return [IO.File]::ReadAllText((Join-Path $InputPackage $rel))}
function Write-Output([string]$rel,[string]$data){$path=Join-Path $OutputOverlay $rel; [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))|Out-Null; [IO.File]::WriteAllText($path,$data,$utf8)}
function Get-Id([int]$year){return "$idPrefix$($year%100)($faction)"}
function Assert-New([string]$s){if($s.Contains($idPrefix)){throw 'Existing ambulance IDs; use clean effective input'}}
$configs=@(
 @{faction='fra';asset='ww1polish_fordt_ambulance';driver='fra_taxi';medic='fra_medic';driverCost=15;medicCost=15;stages=@(13,25,48);medicNodes=@('squad_medic_2_fra_con(fra)','squad_medic_3_fra_con(fra)','squad_medic_4_fra_con(fra)');model='Ford T'},
 @{faction='ita';asset='ww1polish_fiat15_ambulance';driver='ita_moto';medic='ita_medic';driverCost=10;medicCost=12;stages=@(1,25,48);medicNodes=@('squad_medic_1_ita_con_15(ita)','squad_medic_1_ita_con_16(ita)','squad_medic_1_ita_con_18(ita)');model='Fiat 15'}
)
foreach($cfg in $configs){
$faction=$cfg.faction;$asset=$cfg.asset;$idPrefix="squad_${asset}_";$stages=$cfg.stages;$medicNodes=$cfg.medicNodes
$cost=185+$cfg.driverCost+2*$cfg.medicCost
$conquestRel="resource/set/multiplayer/units/conquest/units_${faction}_ww1.set"
$researchRel="resource/set/dynamic_campaign/unit_research_${faction}.set"
$conquest=Read-Input $conquestRel; Assert-New $conquest
$research=Read-Input $researchRel; Assert-New $research
$crewPrices=Read-Input "resource/set/multiplayer/units/conquest/inf_${faction}_ww1.set"
$newConquest='';$newResearch='';$skirmish=@{}
for($i=0;$i -lt 3;$i++){
 $year=$years[$i];$era=$eras[$i];$id=Get-Id $year
 foreach($pair in @(@($cfg.driver,$cfg.driverCost),@($cfg.medic,$cfg.medicCost))){$breed=$pair[0];$price=$pair[1];if($crewPrices -notmatch ('(?m)^\{"mp/'+$faction+'/'+$year+'/'+$breed+'"[^\r\n]*cost\('+$price+'\)')){throw "Missing native Conquest price: $year/$breed"}}
 $inf=Read-Input "resource/set/multiplayer/units/ww1_skirmish/$era/inf_${faction}.set"
 foreach($pair in @(@($cfg.driver,$cfg.driverCost),@($cfg.medic,$cfg.medicCost))){$breed=$pair[0];$price=$pair[1];if($inf -notmatch ('(?m)^\{"mp/'+$faction+'/'+$year+'/'+$breed+'"[^\r\n]*\{cost '+$price+'\}')){throw "Missing native Skirmish price: $year/$breed"}}
 $content="$asset ( mp/$faction/$year/$($cfg.driver):1 mp/$faction/$year/$($cfg.medic):2 )"
 $newConquest+="`r`n{`"$id`"`r`n  {charge {delay 0} {interval 90}}`r`n  {content `"$content`"}`r`n  {tags `"conquest conquestonly $faction $year vehicle medic`"}`r`n  {level 1} {cost $cost} {research_stage $($stages[$i])} {research_stage_max $($maxStages[$i])}`r`n  {squad_cost_factor 1} {button `"vehicles`"} {cp 10} {cw 2}`r`n}`r`n"
 $medic=[regex]::Match($research, '(?m)^\{"'+[regex]::Escape($medicNodes[$i])+'"[^\r\n]*position\s+(\d+)\s+(\d+)\}')
 if(!$medic.Success){throw "Missing medical research anchor $($medicNodes[$i])"}
 $x=[int]$medic.Groups[1].Value+1;$y=[int]$medic.Groups[2].Value
 if($research -match "\bposition\s+$x\s+$y\}"){throw "Research coordinate occupied: $x $y"}
 $newResearch+="{`"$id`" requires `"$($medicNodes[$i])`" costs 1 position $x $y}`r`n"
 $rel="resource/set/multiplayer/units/ww1_skirmish/$era/units_${faction}.set"
 $s=Read-Input $rel;Assert-New $s
 $skirmish[$rel]=$s.TrimEnd()+"`r`n`r`n{`"$id`"`r`n  {charge {delay 0} {interval 90}}`r`n  {content `"$content`"}`r`n  {tags `"all $faction $era vehicle medic`"}`r`n  {group `"wheel1`"} {button `"vehicles`"}`r`n  {level 1} {cost $cost} {squad_cost_factor 1} {round_multiple 5.0}`r`n  {cp 10} {cw 2}`r`n}`r`n"
}
$engAnchor=[regex]::Match($research,'(?m)^; --- 04 Engineering ---')
if(!$engAnchor.Success){throw 'Missing Engineering section after Medical'}
$research=$research.Insert($engAnchor.Index,"; --- $($cfg.model) medical transport ---`r`n$newResearch`r`n")
Write-Output $conquestRel ($conquest.TrimEnd()+"`r`n; --- $($cfg.model) medical transport ---`r`n"+$newConquest)
Write-Output $researchRel $research
foreach($rel in $skirmish.Keys){Write-Output $rel $skirmish[$rel]}
$labels=@{fr='Ambulance';de='Krankenwagen';es='Ambulancia';it='Ambulanza';pl='Ambulans';ru='Санитарный автомобиль';ua='Санітарний автомобіль';tr='Ambulans';ch='救护车';default='Ambulance'}
foreach($locale in $labels.Keys){$ext=if($locale -eq 'default'){'pot'}else{'po'};$s="msgid `"`"`r`nmsgstr `"`"`r`n`"Content-Type: text/plain; charset=UTF-8\n`"`r`n`r`n";foreach($context in @('desc/entity/'+$asset)+@($years|ForEach-Object{'desc/squad/'+(Get-Id $_)})){$s+="msgctxt `"$context`"`r`nmsgid `"$($cfg.model) - Ambulance`"`r`nmsgstr `"$(if($locale -ne 'default'){$cfg.model+' - '+$labels[$locale]})`"`r`n`r`n"};Write-Output "localizations/$locale/interface/text/desc/desc_squad_${asset}.$ext" $s}
}
Write-Host 'Generated French and Italian 3-era ambulance overlay; 10 roster/research files, 20 catalogs across 10 locales. Requires model and icon assets from separate overlay.'
