param([Parameter(Mandatory)][string]$InputPackage,[Parameter(Mandatory)][string]$OutputOverlay)
$ErrorActionPreference='Stop'
$source=Join-Path $InputPackage 'localizations/default'
$utf8=[Text.UTF8Encoding]::new($false,$true)
$pattern='(?m)^msgctxt "([^"\r\n]+)"\r?\nmsgid "([^"\r\n]*)"\r?\nmsgstr ""(?:\r?\n|$)'
$contextPattern='(?m)^msgctxt "([^"\r\n]+)"'
$all=[Collections.Generic.Dictionary[string,Collections.Generic.List[object]]]::new([StringComparer]::Ordinal)
$files=@{};$originalBytes=@{};$beforeTotal=0
foreach($f in Get-ChildItem -LiteralPath $source -Recurse -Filter *.pot -File){$rel=$f.FullName.Substring($source.Length).TrimStart('\','/');$bytes=[IO.File]::ReadAllBytes($f.FullName);$s=$utf8.GetString($bytes);$files[$rel]=$s;$originalBytes[$rel]=$bytes
 $matches=[regex]::Matches($s,$pattern);$recordsByIndex=@{};foreach($record in $matches){$recordsByIndex[$record.Index]=$record};$ctxs=[regex]::Matches($s,$contextPattern);$beforeTotal+=$ctxs.Count
 foreach($m in $ctxs){$k=$m.Groups[1].Value;if(!$all.ContainsKey($k)){$all[$k]=[Collections.Generic.List[object]]::new()};$record=$recordsByIndex[$m.Index];$all[$k].Add([pscustomobject]@{File=$rel;Index=$m.Index;Match=$record;Label=if($record){$record.Groups[2].Value}else{''}})}
}
function Select-Label([string]$context,[object[]]$entries){
 if($context -ceq 'desc/entity/putilov-garfld_red'){return 'Garford-Putilov'}
 if($context -ceq 'desc/entity/lanchester_gun'){return 'Lanchester Cannon'}
 if($context -ceq 'desc/entity/villar_perosa_shield'){return $entries[0].Label}
 if($context -ceq 'info/special/m1867_107mm_krupp_how'){return '<c(c3baae)>Medium Howitzer</c>'}
 if($context -ceq 'desc/squad/squad_debreczener_landwehrhusarenregiment_2_con_16(aus)'){return '<c(A5A095)>(4)</c> Ku Debreczener Landwehr (1916)'}
 if($context -cmatch '^desc/squad/squad_kk_1st_army_([1-4])_con_(14|15|16|18)\(aus\)$'){return '<c(A5A095)>('+$Matches[1]+')</c> Kk 1st Army (19'+$Matches[2]+')'}
 throw "Unknown duplicate context outside audited scope: $context"
}
$changes=@{};$decisions=[Collections.Generic.List[object]]::new();$removed=0
$allowedNames=@('desc_squad_tboe_aus.pot','set_vehicles_armored_car.pot','set_vehicles_cannon.pot','desc_squad_ww1polish_garford_v16.pot')
foreach($k in $all.Keys){$entries=@($all[$k]);if($entries.Count -le 1){continue};if($entries.Count -ne 2){throw "Unexpected duplicate count for $k"};if(!$entries[0].Match -or !$entries[1].Match){throw "Duplicate contains multiline records: $k"};if($entries[0].File -cne $entries[1].File -and $k -cne 'desc/entity/putilov-garfld_red'){throw "Unexpected cross-file duplicate: $k"};$label=Select-Label $k $entries;$keep=@($entries|Where-Object{$_.Label -ceq $label});if($keep.Count -ne 1){throw "Audited keeper not uniquely found: $k"};$drop=@($entries|Where-Object{$_.Index -ne $keep[0].Index -or $_.File -cne $keep[0].File});$f=$drop[0].File;if((Split-Path $f -Leaf) -cnotin $allowedNames){throw "Outside audited file allow-list: $f"};if($k -ceq 'desc/entity/putilov-garfld_red' -and ((Split-Path $f -Leaf) -cne 'desc_squad_ww1polish_garford_v16.pot' -or (Split-Path $keep[0].File -Leaf) -cne 'set_vehicles_armored_car.pot')){throw 'Wrong Garford record selection'};if(!$changes.ContainsKey($f)){$changes[$f]=[Collections.Generic.List[object]]::new()};$changes[$f].Add($drop[0].Match);$removed++;$decisions.Add([pscustomobject]@{Context=$k;File=$f;Kept=$label;Removed=$drop[0].Label})}
if($removed -ne 19){throw "Expected 19 known exact duplicates after Garford V16, found $removed"}
foreach($f in $changes.Keys){$s=$files[$f];foreach($m in ($changes[$f]|Sort-Object Index -Descending)){$s=$s.Remove($m.Index,$m.Length)};$files[$f]=$s}
$after=[Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal);$afterTotal=0
foreach($f in $files.Keys){foreach($m in [regex]::Matches($files[$f],$contextPattern)){$k=$m.Groups[1].Value;if(!$after.ContainsKey($k)){$after[$k]=0};$after[$k]++;$afterTotal++}}
if($after.Count -ne $all.Count -or $afterTotal -ne ($beforeTotal-$removed)){throw 'Context count changed unexpectedly'}
foreach($k in $all.Keys){if(!$after.ContainsKey($k) -or $after[$k] -ne 1){throw "Context uniqueness failed: $k"}}
foreach($f in $changes.Keys){$dest=Join-Path $OutputOverlay ('localizations/default/'+$f);[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))|Out-Null;[IO.File]::WriteAllBytes($dest,$utf8.GetBytes($files[$f]))}
$caseVariants=@($after.Keys|Group-Object -CaseSensitive:$false|Where-Object Count -gt 1|ForEach-Object{,@($_.Group)})
$report=[ordered]@{BeforeRecords=$beforeTotal;AfterRecords=$afterTotal;DistinctContexts=$after.Count;ExactDuplicateGroupsRemoved=$removed;ExactDuplicatesRemaining=0;ModifiedFiles=@($changes.Keys|Sort-Object);CaseVariantsPreserved=$caseVariants;Decisions=@($decisions|Sort-Object Context);Notes='Byte-preserving UTF-8 read/write; removes only redundant complete three-line duplicate records; preserves all distinct contexts, headings, comments and original line endings; no gameplay or other locale changes.'}
[IO.File]::WriteAllText((Join-Path $OutputOverlay 'validation.json'),($report|ConvertTo-Json -Depth 6),$utf8)
$report|ConvertTo-Json -Depth 2
