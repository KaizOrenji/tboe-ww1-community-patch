
param(
 [Parameter(Mandatory)][string]$GameRoot,
 [Parameter(Mandatory)][string]$WorkshopMod,
 [string]$Output=(Join-Path $PSScriptRoot 'build')
)
$ErrorActionPreference='Stop'
$GameRoot=(Resolve-Path -LiteralPath $GameRoot).Path
$WorkshopMod=(Resolve-Path -LiteralPath $WorkshopMod).Path
$gameRes=Join-Path $GameRoot 'resource';$modRes=Join-Path $WorkshopMod 'resource'
foreach($p in @((Join-Path $gameRes 'gamelogic.pak'),(Join-Path $gameRes 'interface\scene.pak'),(Join-Path $modRes 'set.pak'),(Join-Path $modRes 'interface.pak'),(Join-Path $modRes 'script.pak'))){if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing required local input: $p"}}
$Output=[IO.Path]::GetFullPath($Output)
# Refuse to overwrite any existing folder, including originals or earlier builds.
if(Test-Path -LiteralPath $Output){throw 'Use a new empty/nonexistent output directory.'}
if($Output.StartsWith($GameRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase) -or $Output.StartsWith($WorkshopMod+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Build destination cannot be inside game or mod installation'}
[IO.Directory]::CreateDirectory($Output)|Out-Null
$s=Join-Path $PSScriptRoot 'scripts'
$c=Join-Path $Output 'conquest';$sk=Join-Path $Output 'skirmish';$fix=Join-Path $Output 'fixes'
& (Join-Path $s 'Build-Conquest.ps1') -SourcePak (Join-Path $modRes 'set.pak') -Output $c -BaseResource $gameRes
& node (Join-Path $s 'generate-skirmish.cjs') $modRes (Join-Path $sk 'patch') $gameRes
if($LASTEXITCODE -ne 0){throw 'Skirmish generation failed.'}
& (Join-Path $s 'generate-icons.ps1') -Lab $sk -ModResource $modRes
& node (Join-Path $s 'pack-icons.cjs') $sk
if($LASTEXITCODE -ne 0){throw 'Icon archive generation failed.'}
& (Join-Path $s 'fix-dds.ps1') -ModResource $modRes -Output $fix
& (Join-Path $s 'fix-headwear.ps1') -ModResource $modRes -GameResource $gameRes -Output $fix
& (Join-Path $s 'fix-squad-labels.ps1') -Mod $WorkshopMod -Output $fix
& (Join-Path $s 'fix-french-lobby.ps1') -GameRoot $GameRoot -Output $fix
& (Join-Path $s 'fix-localizations.ps1') -Mod $WorkshopMod -Output $fix
& (Join-Path $s 'fix-preview-label.ps1') -GameRoot $GameRoot -Output $fix
& (Join-Path $s 'fix-coalition-flags.ps1') -ModResource $modRes -Output $fix
& (Join-Path $s 'Build-Skirmish8v8.ps1') -ModRoot $WorkshopMod -OutputRoot $fix
& (Join-Path $s 'build-portraits.ps1') -Lab $Output -ModResource $modRes -GameResource $gameRes
& (Join-Path $s 'build-native-icons-v7.ps1') -ModResource $modRes -SkirmishResource (Join-Path $sk 'patch\resource') -InputArchive (Join-Path $Output 'conquest-portraits\interface.pak') -Output (Join-Path $Output 'skirmish-native-v7')
& (Join-Path $s 'build-category-style-v8.ps1') -ModResource $modRes -SkirmishResource (Join-Path $sk 'patch\resource') -InputArchive (Join-Path $Output 'skirmish-native-v7\interface.pak') -Output (Join-Path $Output 'skirmish-style-v8')
$v9=Join-Path $Output 'skirmish-tabs-v9'
& (Join-Path $s 'split-infantry-v9.ps1') -SkirmishResource (Join-Path $sk 'patch\resource') -Output $v9
& (Join-Path $s 'build-category-tabs-v9.ps1') -ModResource $modRes -SkirmishResource (Join-Path $sk 'patch\resource') -InputArchive (Join-Path $Output 'skirmish-style-v8\interface.pak') -Output $v9 -TabManifest (Join-Path $v9 'tab-manifest.csv')
$v10Skirmish=Join-Path $Output 'skirmish-logistics-v10'
& (Join-Path $s 'expand-logistics-v10.ps1') -ModResource $modRes -V9Resource (Join-Path $v9 'patch\resource') -BaseSkirmishResource (Join-Path $sk 'patch\resource') -Output $v10Skirmish
& (Join-Path $s 'build-logistics-icons-v10.ps1') -ModResource $modRes -InputArchive (Join-Path $v9 'interface.pak') -Manifest (Join-Path $v10Skirmish 'logistics-manifest.csv') -Output $v10Skirmish
$pkg=Join-Path $Output 'package';[IO.Directory]::CreateDirectory($pkg)|Out-Null
foreach($source in @($fix,(Join-Path $c 'patch'),(Join-Path $sk 'patch'))){
 foreach($kind in @('resource','localizations')){
  $base=Join-Path $source $kind;if(!(Test-Path -LiteralPath $base)){continue}
  foreach($p in Get-ChildItem -LiteralPath $base -Recurse -File){
   $relative=$p.FullName.Substring($source.Length+1);$dst=Join-Path $pkg $relative
   if($relative -eq 'resource\interface.pak'){continue}
   if(Test-Path -LiteralPath $dst){if((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $p.FullName).Hash){throw "Collision: $relative"};continue}
   [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
  }
 }
}
# Explicit, validated category-only overlays. No mode or roster-wide replacement.
$v9Patch=Join-Path $v9 'patch'
foreach($p in Get-ChildItem -LiteralPath $v9Patch -Recurse -File){
 $rel=$p.FullName.Substring($v9Patch.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/set/multiplayer/units/ww1_skirmish/(early|mid|late)/units_(aus|bel|bul|eng|fra|ger|ita|rus|srb|tur)[.]set$'){throw "Unexpected V9 override $rel"}
 $dst=Join-Path $pkg $rel
 if(!(Test-Path -LiteralPath $dst)){throw "V9 destination missing original generated roster $rel"}
 if(([IO.File]::ReadAllText($p.FullName) -replace '\{button "inf1[bc]"\}','{button "inf1"}') -cne [IO.File]::ReadAllText($dst)){throw "V9 change beyond button assignment $rel"}
 Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
# V10 only appends five validated non-combat logistics identities to the V9 rosters and purchase lists.
$v10Patch=Join-Path $v10Skirmish 'patch'
foreach($p in Get-ChildItem -LiteralPath $v10Patch -Recurse -File){
 $rel=$p.FullName.Substring($v10Patch.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/(?:set/multiplayer/units/ww1_skirmish/(?:early|mid|late)/units_(?:aus|bel|rus)[.]set|set/multiplayer/units/ww1_skirmish/late/inf_rus[.]set|script/multiplayer/units/(?:aus|bel|rus)/(?:early|mid|late)[.](?:aus|bel|rus)[.]lua)$'){throw "Unexpected V10 Skirmish override $rel"}
 $dst=Join-Path $pkg $rel
 if(!(Test-Path -LiteralPath $dst)){throw "V10 destination missing V9 roster $rel"}
 Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
Copy-Item -LiteralPath (Join-Path $v10Skirmish 'interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'mod.info') -Destination $pkg
& node (Join-Path $s 'generate-localization-v6.cjs') $Output $WorkshopMod $GameRoot
if($LASTEXITCODE -ne 0){throw 'V6 localization generation failed.'}
$loc=Join-Path $Output 'localization-v6\localizations'
foreach($p in Get-ChildItem -LiteralPath $loc -Recurse -File){
 $rel=$p.FullName.Substring($loc.Length+1);$dst=Join-Path (Join-Path $pkg 'localizations') $rel
 if((Test-Path -LiteralPath $dst) -and $rel -notin @('fr\interface\text\dlg_mp.po','fr\interface\text\doctrines_ww1polish.po')){throw "Unexpected V6 duplicate file $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null
 Copy-Item -LiteralPath $p.FullName -Destination $dst
}
# Conquest logistics shares the five V10 identities and the skirmish-generated icon archive.
$v10Con=Join-Path $Output 'conquest-vehicles-v10\patch'
& (Join-Path $s 'Build-ConquestVehiclesV10.ps1') -ModRoot $WorkshopMod -PackageRoot $pkg -OutputRoot $v10Con
foreach($p in Get-ChildItem -LiteralPath (Join-Path $v10Con 'resource\set') -Recurse -File){
 $rel=$p.FullName.Substring($v10Con.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/set/(dynamic_campaign/unit_research_(aus|bel|rus)[.]set|multiplayer/units/conquest/units_(aus|bel|rus)_ww1[.]set)$'){throw "Unexpected V10 Conquest override $rel"}
 $dst=Join-Path $pkg $rel;[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem -LiteralPath (Join-Path $v10Con 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($v10Con.Length+1);$dst=Join-Path $pkg $rel
 if(Test-Path -LiteralPath $dst){throw "Unexpected V10 localization collision: $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
}
# V11 character catalogue additions using exact verified source breeds/visuals.
$v11Con=Join-Path $Output 'conquest-characters-v11\patch'
& (Join-Path $s 'Build-ConquestCharactersV11.ps1') -ModRoot $WorkshopMod -PackageRoot $pkg -OutputRoot $v11Con
$v11=Join-Path $Output 'skirmish-characters-v11'
& (Join-Path $s 'expand-character-roster-v11.ps1') -ModResource $modRes -BaseSkirmishResource (Join-Path $sk 'patch\resource') -V9Resource (Join-Path $v9 'patch\resource') -V10Resource (Join-Path $v10Skirmish 'patch\resource') -ConquestV11Resource (Join-Path $v11Con 'resource') -Manifest (Join-Path $v11Con 'manifest.csv') -Output $v11
& (Join-Path $s 'build-character-icons-v11.ps1') -ModResource $modRes -InputArchive (Join-Path $v10Skirmish 'interface.pak') -Manifest (Join-Path $v11 'character-art-manifest.csv') -Output $v11
foreach($p in Get-ChildItem (Join-Path $v11Con 'resource\set') -Recurse -File){
 $rel=$p.FullName.Substring($v11Con.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/set/(dynamic_campaign/unit_research_(eng|fra|ita|rus)[.]set|multiplayer/units/conquest/(units_(eng|fra|ita|rus)_ww1|inf_ita_ww1)[.]set)$'){throw "Unexpected V11 Conquest overlay $rel"}
 $dst=Join-Path $pkg $rel;[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem (Join-Path $v11Con 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($v11Con.Length+1);$dst=Join-Path $pkg $rel;if(Test-Path -LiteralPath $dst){throw "Unexpected V11 localization collision $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
}
$v11Patch=Join-Path $v11 'patch'
foreach($p in Get-ChildItem (Join-Path $v11Patch 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($v11Patch.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/(?:set/multiplayer/units/ww1_skirmish/(?:early|mid|late)/(?:units|inf)_(?:eng|fra|ita|rus)[.]set|script/multiplayer/units/(?:eng|fra|ita|rus)/(?:early|mid|late)[.](?:eng|fra|ita|rus)[.]lua)$'){throw "Unexpected V11 Skirmish overlay $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing base V11 file $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
Copy-Item -LiteralPath (Join-Path $v11 'interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak') -Force
# Final V12 support: source-backed gaps and exactly one supply wagon per role/era.
$v12=Join-Path $Output 'skirmish-support-v12'
& (Join-Path $s 'expand-support-v12.ps1') -ModResource $modRes -EffectiveResources @((Join-Path $v11 'patch\resource'),(Join-Path $v10Skirmish 'patch\resource'),(Join-Path $v9 'patch\resource'),(Join-Path $sk 'patch\resource')) -Output $v12
& (Join-Path $s 'build-character-icons-v11.ps1') -ModResource $modRes -InputArchive (Join-Path $v11 'interface.pak') -Manifest (Join-Path $v12 'character-art-manifest.csv') -Output (Join-Path $v12 'character-icons')
& (Join-Path $s 'build-wagon-icons-v12.ps1') -ModResource $modRes -InputArchive (Join-Path $v12 'character-icons\interface.pak') -Manifest (Join-Path $v12 'wagon-art-manifest.csv') -Output $v12
& (Join-Path $s 'localize-support-v12.ps1') -Manifest (Join-Path $v12 'manifest.csv') -Output $v12
$v12Patch=Join-Path $v12 'patch'
foreach($p in Get-ChildItem (Join-Path $v12Patch 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($v12Patch.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/(?:set/multiplayer/units/ww1_skirmish/(?:early|mid|late)/(?:units|inf)_(?:aus|bul|rus|tur)[.]set|script/multiplayer/units/(?:aus|bul|rus|tur)/(?:early|mid|late)[.](?:aus|bul|rus|tur)[.]lua)$'){throw "Unexpected V12 Skirmish override $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "No prior V12 file $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem (Join-Path $v12Patch 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($v12Patch.Length+1);$dst=Join-Path $pkg $rel;if(Test-Path -LiteralPath $dst){throw "Unexpected V12 localization collision $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
}
$v12Con=Join-Path $Output 'conquest-support-v12\patch'
& (Join-Path $s 'Build-ConquestSupportV12.ps1') -ModRoot $WorkshopMod -PackageRoot $pkg -SkirmishV12Root $v12 -OutputRoot $v12Con
foreach($p in Get-ChildItem (Join-Path $v12Con 'resource\set') -Recurse -File){
 $rel=$p.FullName.Substring($v12Con.Length+1);if($rel.Replace('\','/') -notmatch '^resource/set/(dynamic_campaign/unit_research_(bul|rus|tur)[.]set|multiplayer/units/conquest/units_(bul|rus|tur)_ww1[.]set)$'){throw "Unexpected V12 Conquest overlay $rel"}
 $dst=Join-Path $pkg $rel;[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem (Join-Path $v12Con 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($v12Con.Length+1);$dst=Join-Path $pkg $rel;if(Test-Path -LiteralPath $dst){throw "Unexpected V12 Conquest locale collision $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
}
Copy-Item -LiteralPath (Join-Path $v12 'interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak') -Force
# Add only the validated Conquest-only horse wagon portrait aliases to the packed native archive.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive=[IO.Compression.ZipFile]::Open((Join-Path $pkg 'resource\interface.pak'),[IO.Compression.ZipArchiveMode]::Update)
try{
 $base=Join-Path $v12Con 'resource'
 foreach($p in Get-ChildItem (Join-Path $base 'interface\scene') -Recurse -File){
  $rel=$p.FullName.Substring($base.Length+1).Replace('\','/');if($archive.GetEntry($rel)){throw "Unexpected V12 art collision $rel"}
  $entry=$archive.CreateEntry($rel,[IO.Compression.CompressionLevel]::Fastest);$dst=$entry.Open();$src=$p.OpenRead();try{$src.CopyTo($dst)}finally{$src.Dispose();$dst.Dispose()}
 }
}finally{$archive.Dispose()}
# V14 is a core, source-backed catalogue expansion. V13 local model files are deliberately absent.
$v14=Join-Path $Output 'passenger-v14'
& (Join-Path $s 'expand-passenger-v14.ps1') -EffectivePackage $pkg -ModResource $modRes -Output $v14
& (Join-Path $s 'build-passenger-icons-v14.ps1') -ModResource $modRes -InputArchive (Join-Path $pkg 'resource\interface.pak') -Manifest (Join-Path $v14 'manifest.csv') -Output $v14
$v14Patch=Join-Path $v14 'patch'
foreach($p in Get-ChildItem (Join-Path $v14Patch 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($v14Patch.Length+1)
 if($rel.Replace('\','/') -notmatch '^resource/(?:set/multiplayer/units/ww1_skirmish/(?:early|mid|late)/units_(?:eng|rus)[.]set|script/multiplayer/units/(?:eng|rus)/(?:early|mid|late)[.](?:eng|rus)[.]lua)$'){throw "Unexpected V14 Skirmish override $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing prior V14 roster $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem (Join-Path $v14Patch 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($v14Patch.Length+1);$dst=Join-Path $pkg $rel
 if((Test-Path -LiteralPath $dst) -and $rel.Replace('\','/') -ne 'localizations/default/interface/text/desc/set_vehicles_armored_car.pot'){throw "Unexpected V14 locale collision $rel"}
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
$v14Con=Join-Path $Output 'conquest-transport-v14\patch'
& (Join-Path $s 'Build-ConquestTransportV14.ps1') -ModRoot $WorkshopMod -PackageRoot $pkg -OutputRoot $v14Con
foreach($p in Get-ChildItem (Join-Path $v14Con 'resource\set') -Recurse -File){
 $rel=$p.FullName.Substring($v14Con.Length+1);if($rel.Replace('\','/') -notmatch '^resource/set/(dynamic_campaign/unit_research_(eng|rus)[.]set|multiplayer/units/conquest/units_(eng|rus)_ww1[.]set)$'){throw "Unexpected V14 Conquest overlay $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing prior V14 Conquest $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
Copy-Item -LiteralPath (Join-Path $v14 'interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak') -Force
# V15 separates exact local armored car asset IDs from normal transport in native menu categories.
$v15=Join-Path $Output 'armored-tabs-v15'
& (Join-Path $s 'split-armored-tabs-v15.ps1') -ModResource $modRes -EffectiveResources @((Join-Path $pkg 'resource')) -Output $v15
& (Join-Path $s 'build-armored-tabs-v15.ps1') -ModResource $modRes -InputArchive (Join-Path $pkg 'resource\interface.pak') -Output $v15 -TabManifest (Join-Path $v15 'tab-art-manifest.csv')
$v15Patch=Join-Path $v15 'patch'
foreach($p in Get-ChildItem (Join-Path $v15Patch 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($v15Patch.Length+1);if($rel.Replace('\','/') -notmatch '^resource/set/multiplayer/units/ww1_skirmish/(early|mid|late)/units_(aus|bel|bul|eng|fra|ger|ita|rus|srb|tur)[.]set$'){throw "Unexpected V15 override $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing prior V15 roster $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
Copy-Item -LiteralPath (Join-Path $v15 'interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak') -Force
# V16 uses existing native entities only. The optional model-art workflow remains separate.
$garford=Join-Path $Output 'garford-catalog-v16'
& (Join-Path $s 'Build-GarfordCatalogV16.ps1') -InputPackage $pkg -SourceResource $modRes -OutputOverlay $garford
foreach($p in Get-ChildItem (Join-Path $garford 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($garford.Length+1);if($rel.Replace('\','/') -match '^resource/interface/scene/(unit_icon|unit_icon_small|portrait_squad)/putilov-garfld_red(?:_0[0-3][.]tga|[.]ebm)$'){continue}
 if($rel.Replace('\','/') -notmatch '^resource/(?:set/dynamic_campaign/unit_research_rus[.]set|set/multiplayer/units/conquest/units_rus_ww1[.]set|set/multiplayer/units/ww1_skirmish/late/(?:units|inf)_rus[.]set|script/multiplayer/units/rus/late[.]rus[.]lua)$'){throw "Unexpected Garford overlay $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing Garford base file $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
foreach($p in Get-ChildItem (Join-Path $garford 'localizations') -Recurse -File){
 $rel=$p.FullName.Substring($garford.Length+1);$dst=Join-Path $pkg $rel;if(Test-Path -LiteralPath $dst){throw "Unexpected Garford locale collision $rel"};[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null;Copy-Item -LiteralPath $p.FullName -Destination $dst
}
$archive=[IO.Compression.ZipFile]::Open((Join-Path $pkg 'resource\interface.pak'),[IO.Compression.ZipArchiveMode]::Update)
try{$base=Join-Path $garford 'resource';foreach($p in Get-ChildItem (Join-Path $base 'interface\scene') -Recurse -File){$rel=$p.FullName.Substring($base.Length+1).Replace('\','/');if($archive.GetEntry($rel)){throw "Garford icon collision $rel"};$entry=$archive.CreateEntry($rel,[IO.Compression.CompressionLevel]::Fastest);$dst=$entry.Open();$src=$p.OpenRead();try{$src.CopyTo($dst)}finally{$src.Dispose();$dst.Dispose()}}}finally{$archive.Dispose()}
# Existing armored vehicle availability carries forward only with exact source-period game catalog and crew price rows.
$carry=Join-Path $Output 'armored-carry-forward-v16'
& (Join-Path $s 'Build-ArmoredCatalogueCarryForward.ps1') -EffectiveResource (Join-Path $pkg 'resource') -ModResource $modRes -Output $carry
$carryReport=@(Import-Csv (Join-Path $carry 'carry-forward-validation.csv'))
if($carryReport.Count -ne 10 -or @($carryReport | Where-Object Status -ne 'ADDED').Count){throw 'One or more of the ten source-backed armored catalogue carry-forwards could not be verified'}
$carryPatch=Join-Path $carry 'patch'
foreach($p in Get-ChildItem (Join-Path $carryPatch 'resource') -Recurse -File){
 $rel=$p.FullName.Substring($carryPatch.Length+1);if($rel.Replace('\','/') -notmatch '^resource/(?:set/multiplayer/units/ww1_skirmish/(?:mid|late)/(?:units|inf)_(?:aus|bel|eng|fra|ger|ita)[.]set|script/multiplayer/units/(?:aus|bel|eng|fra|ger|ita)/(?:mid|late)[.](?:aus|bel|eng|fra|ger|ita)[.]lua)$'){throw "Unexpected V16 carry-forward override $rel"}
 $dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing carry-forward base $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force
}
# Exact duplicate default context repair is the final locale merge.
$dedup=Join-Path $Output 'default-locale-dedup-v17'
& (Join-Path $s 'Build-DefaultLocaleDedup.ps1') -InputPackage $pkg -OutputOverlay $dedup
foreach($p in Get-ChildItem (Join-Path $dedup 'localizations') -Recurse -File){$rel=$p.FullName.Substring($dedup.Length+1);if($rel.Replace('\','/') -notmatch '^localizations/default/interface/text/desc/[^/]+[.]pot$'){throw "Unexpected default dedup override $rel"};$dst=Join-Path $pkg $rel;if(!(Test-Path -LiteralPath $dst)){throw "Missing dedup base context $rel"};Copy-Item -LiteralPath $p.FullName -Destination $dst -Force}
& (Join-Path $s 'validate-core-v15.ps1') -PackageRoot $pkg -Report (Join-Path $Output 'core-validation.json')
Write-Host "Local source-only core mod built through V16: $pkg (do not redistribute generated files without permission)."
