param([Parameter(Mandatory)][string]$PackageRoot,[Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$VisualRoot,[Parameter(Mandatory)][string]$RenderPath,[Parameter(Mandatory)][string]$IconBuilder,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=[Text.UTF8Encoding]::new($false,$true);$resource=Join-Path $PackageRoot 'resource';$patch=Join-Path $Output 'patch';$id='ww1polish_markii_female';$donor='mark_i_female'
if(Test-Path $patch){if(@(Get-ChildItem -LiteralPath $patch -Force).Count){throw 'Use new empty patch directory'}}
function Read($rel){$p=Join-Path $resource $rel;if(!(Test-Path -LiteralPath $p)){throw "Missing $rel"};[IO.File]::ReadAllText($p,$utf8)}
function WritePatch($rel,$value){$p=Join-Path $patch $rel;[IO.Directory]::CreateDirectory((Split-Path $p -Parent))|Out-Null;[IO.File]::WriteAllText($p,$value,$utf8)}
function Block($text,$name){$m=[regex]::Matches($text,'(?ms)^\{"'+[regex]::Escape($name)+'".*?^\}\r?$');if($m.Count-ne1){throw "Expected exact unique block $name"};$m[0].Value.TrimEnd("`r","`n")}
function AppendRow($t,$row){$nl=if($t.Contains("`r`n")){"`r`n"}else{"`n"};$t+$(if($t.EndsWith("`n")){''}else{$nl})+$row+$nl}
function ZipBytes($z,$entry){$e=$z.GetEntry($entry);if(!$e){throw "Missing native $entry"};$st=$e.Open();$m=[IO.MemoryStream]::new();try{$st.CopyTo($m);return ,$m.ToArray()}finally{$m.Dispose();$st.Dispose()}}
function Hash($bytes){[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]]$bytes))}
# Check native artistic variant: only six explicit VolumeView display lines absent, all other data byte-identical.
$zip=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity\-WW1\Vehicles.pak'))
$prefix='Vehicles/-tank/mark_i_female/';$verified=0;$diffuseVerified=0
try{
 $mdl=$utf8.GetString((ZipBytes $zip ($prefix+$donor+'.mdl')));$newMdl=[IO.File]::ReadAllText((Join-Path $VisualRoot ($id+'.mdl')),$utf8)
 $files=@('tank_chassis_01_group_0_3.ply','tank_chassis_01_group_0_31.ply','wheell00.ply','wheell01.ply','detail1.ply','tank_grille_group_0_2.ply')
 $regex='(?m)^[ \t]*\{VolumeView "(?:'+(($files|ForEach-Object {[regex]::Escape($_)}) -join '|')+')"\}\r?\n'
 if([regex]::Matches($mdl,$regex).Count-ne6 -or [regex]::Replace($mdl,$regex,'')-cne$newMdl){throw 'Unexpected native visual declaration change'}
 $def=$utf8.GetString((ZipBytes $zip ($prefix+$donor+'.def')));$newDef=[IO.File]::ReadAllText((Join-Path $VisualRoot ($id+'.def')),$utf8)
 if($newDef.Replace($id+'.mdl',$donor+'.mdl')-cne$def){throw 'Unexpected native DEF change'}
 foreach($e in $zip.Entries|Where-Object {$_.FullName.StartsWith($prefix) -and $_.Name -and $_.FullName.Substring($prefix.Length) -notmatch '/' -and $_.Name -notmatch '\.(mdl|def)$'}){
   $p=Join-Path $VisualRoot $e.Name;if(!(Test-Path -LiteralPath $p)){throw "Missing native dependency: $($e.Name)"}
   if($e.Name-ceq'mark_i_female_body01_am.dds'){
    $before=[byte[]](ZipBytes $zip $e.FullName);$after=[IO.File]::ReadAllBytes($p)
    if((Hash $before)-ceq(Hash $after)){throw 'Refined historical diffuse was not applied'}
    if($before.Length-ne$after.Length -or [Text.Encoding]::ASCII.GetString($before,84,4)-cne'DXT1' -or [Text.Encoding]::ASCII.GetString($after,84,4)-cne'DXT1'){throw 'Diffuse format/size mismatch'}
    foreach($offset in 12,16,28){if([BitConverter]::ToUInt32($before,$offset)-ne[BitConverter]::ToUInt32($after,$offset)){throw 'Diffuse dimensions or mip count changed'}}
    $diffuseVerified++
   }else{if((Hash (ZipBytes $zip $e.FullName)) -cne (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash){throw "Changed native dependency: $($e.Name)"};$verified++}
 }
}finally{$zip.Dispose()}
if($diffuseVerified-ne1){throw 'Exactly one refined diffuse required'}
$sk='set\multiplayer\units\ww1_skirmish\mid\units_eng.set';$co='set\multiplayer\units\conquest\units_eng_ww1.set';$ai='script\multiplayer\units\eng\mid.eng.lua';$research='set\dynamic_campaign\unit_research_eng.set'
$oldSk=Read $sk;$oldCo=Read $co;$oldAi=Read $ai;$oldR=Read $research
foreach($t in @($oldSk,$oldCo,$oldAi,$oldR)){if($t.Contains('"'+$id+'"')){throw "Already present $id"}}
$srcSk=Block $oldSk $donor;$srcCo=Block $oldCo $donor
if($srcSk -notmatch '\{tags "all eng mid heavy"\}' -or $srcCo -notmatch 'side\(eng\)\s+period\(1916\)\s+min_stage\(32\)'){throw 'Source period or role no longer matches'}
$skBlock=$srcSk.Replace('{"'+$donor+'"','{"'+$id+'"');$coBlock=$srcCo.Replace('{"'+$donor+'"','{"'+$id+'"')
$infSk=Read 'set\multiplayer\units\ww1_skirmish\mid\inf_eng.set';$infCo=Read 'set\multiplayer\units\conquest\inf_eng_ww1.set';$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
$crew=@([regex]::Matches($skBlock,'mp/eng/1916/[^:\s\)\("]+')|ForEach-Object Value|Sort-Object -Unique)
try{foreach($breed in $crew){if(!$set.GetEntry("set/breed/$breed.set") -or !$infSk.Contains('"'+$breed+'"') -or !$infCo.Contains('"'+$breed+'"')){throw "Unregistered donor British crew $breed"}}}finally{$set.Dispose()}
$a=[regex]::Matches($oldAi,'(?m)^[ \t]*\{[^\r\n]*unit = "'+[regex]::Escape($donor)+'"[^\r\n]*\},[ \t]*\r?$');if($a.Count-ne1){throw 'Expected donor AI catalogue row'};$nl=if($oldAi.Contains("`r`n")){"`r`n"}else{"`n"};$insert=$a[0].Value.TrimEnd("`r","`n").Replace('"'+$donor+'"','"'+$id+'"')+$nl;$m=[regex]::Matches($oldAi,'(?m)^  \} \}\s*$');if($m.Count-ne1){throw 'Unexpected AI closure'};$aiIndex=$m[0].Index;$newAi=$oldAi.Insert($aiIndex,$insert)
$pat='(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+(\d+)\s+position\s+(\d+)\s+(\d+)\}'
$nodes=@([regex]::Matches($oldR,$pat));$source=@($nodes|Where-Object {$_.Groups[1].Value-eq$donor});if($source.Count-ne1){throw 'One donor research node required'};$cost=[int]$source[0].Groups[3].Value;$row=[int]$source[0].Groups[5].Value;$cell=11
if($nodes|Where-Object {$_.Groups[4].Value-eq[string]$cell -and $_.Groups[5].Value-eq[string]$row}){throw 'Research cell no longer free; do not overwrite existing node'}
$researchLine='{"'+$id+'" requires "'+$donor+'" costs '+$cost+' position '+$cell+' '+$row+'}'
$newR=AppendRow $oldR ('; V19 historical visual variant; uses native Mark I gameplay'+$nl+$researchLine)
$newNodes=@([regex]::Matches($newR,$pat));if($newNodes.Count-ne($nodes.Count+1)){throw 'Research node count mismatch'}
$ids=@{};$xy=@{};foreach($n in $newNodes){$key=$n.Groups[1].Value;$pos=$n.Groups[4].Value+','+$n.Groups[5].Value;if($ids.ContainsKey($key)-or$xy.ContainsKey($pos)){throw "Duplicate node or position $key $pos"};$ids[$key]=$n;$xy[$pos]=$true}
$state=@{};function Visit($key){if(!$ids.ContainsKey($key)){throw "Missing dependency $key"};if($state[$key]-eq1){throw "Cycle $key"};if($state[$key]-eq2){return};$state[$key]=1;foreach($dep in $ids[$key].Groups[2].Value.Split(' ',[StringSplitOptions]::RemoveEmptyEntries)){Visit $dep};$state[$key]=2};foreach($k in $ids.Keys){Visit $k}
$newSk=AppendRow $oldSk $skBlock;$newCo=AppendRow $oldCo $coBlock
if(!$newSk.StartsWith($oldSk,[StringComparison]::Ordinal)-or !$newCo.StartsWith($oldCo,[StringComparison]::Ordinal)-or !$newR.StartsWith($oldR,[StringComparison]::Ordinal)-or $newAi.Remove($aiIndex,$insert.Length)-cne$oldAi){throw 'Existing catalogue content altered'}
WritePatch ('resource\'+$sk) $newSk;WritePatch ('resource\'+$co) $newCo;WritePatch ('resource\'+$ai) $newAi;WritePatch ('resource\'+$research) $newR
$dest=Join-Path $patch ('resource\entity\-WW1\Vehicles\-tank\'+$id);[IO.Directory]::CreateDirectory($dest)|Out-Null;foreach($p in Get-ChildItem -LiteralPath $VisualRoot -File){[IO.File]::Copy($p.FullName,(Join-Path $dest $p.Name),$false)}
& $IconBuilder -RenderPath $RenderPath -Ids @($id) -OutputResource (Join-Path $patch 'resource');if(!$?){throw 'Icon generation failed'}
$names=[ordered]@{
 default='Mark II Female F53 (1917; historical visual recreation, Mk I gameplay)';
 fr='Mark II Femelle F53 (1917 ; recréation visuelle, jeu Mk I)';
 de='Mark II Female F53 (1917, historische Nachbildung; Mk-I-Spielwerte)';
 es='Mark II femenino F53 (1917, recreación visual; juego Mk I)';
 it='Mark II femmina F53 (1917, ricostruzione visiva; gioco Mk I)';
 pl='Mark II żeński F53 (1917, rekonstrukcja wyglądu; zasady Mk I)';
 ru='Mark II Female F53 (1917, воссозданный облик; механика Mk I)';
 ua='Mark II Female F53 (1917, відтворений вигляд; механіка Mk I)';
 tr='Mark II Female F53 (1917, tarihî görsel canlandırma; Mk I oynanışı)';
 ch='Mark II 雌型 F53（1917，历史外观重制；Mk I 玩法）'
}
foreach($lang in $names.Keys){$lines=@('msgid ""','msgstr ""','"Content-Type: text/plain; charset=UTF-8\n"','');foreach($type in 'squad','entity'){$ctx='desc/'+$type+'/'+$id;$exists=Join-Path $PackageRoot ('localizations/'+$lang);if(Test-Path $exists){if(Get-ChildItem $exists -Recurse -File|Select-String -SimpleMatch ('msgctxt "'+$ctx+'"')|Select-Object -First 1){throw "Locale context collision $lang/$ctx"}};$lines+=('msgctxt "'+$ctx+'"','msgid "'+$names.default+'"','msgstr "'+$(if($lang-eq'default'){''}else{$names[$lang]})+'"','')};$ext=if($lang-eq'default'){'pot'}else{'po'};WritePatch ("localizations\$lang\interface\text\desc\desc_ww1polish_markii_v20.$ext") ($lines -join $nl)}
$report=[ordered]@{Id=$id;Donor=$donor;Faction='eng';GamePeriod='mid (1916/17)';HistoricalYear=1917;ResearchPosition=@($cell,$row);ResearchCostInherited=$cost;ResearchRequires=$donor;PreviousNodes=$nodes.Count;NewNodes=$newNodes.Count;SkirmishValuesInherited=$true;ConquestValuesInherited=$true;Crew=$crew;NativeDependenciesVerified=$verified;OriginalDiffuseDimensionsAndMipsVerified=$diffuseVerified;OnlyDisplayAttachmentsRemoved=6;NativeDefPathOnly=$true;Locales=$names.Count;RenderedArtIds=1;ExpectedTgaFrames=12;ExistingContentUnchanged=$true;HistoricalReferences=@('https://www.bournemouth.ac.uk/news/2014-10-29/bu-academics-work-wwi-tank-restoration','https://collection.nam.ac.uk/detail.php?acc=1995-03-84-23');Notes='Historical visual recreation, not an exact replica; original Mark I donor gameplay unchanged. Documented F53/285 painted markings; static native reimport and front/side/rear render validated, not runtime-tested. No publication without upstream permission.'}
$report|ConvertTo-Json -Depth 6|Set-Content (Join-Path $Output 'validation.json') -Encoding UTF8
Get-Content (Join-Path $Output 'validation.json') -Raw

