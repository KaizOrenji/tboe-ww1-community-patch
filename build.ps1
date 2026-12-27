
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
& (Join-Path $s 'Build-Skirmish8v8.ps1') -ModRoot $WorkshopMod -OutputRoot $fix
& (Join-Path $s 'build-portraits.ps1') -Lab $Output -ModResource $modRes -GameResource $gameRes
& (Join-Path $s 'build-native-icons-v7.ps1') -ModResource $modRes -SkirmishResource (Join-Path $sk 'patch\resource') -InputArchive (Join-Path $Output 'conquest-portraits\interface.pak') -Output (Join-Path $Output 'skirmish-native-v7')
& (Join-Path $s 'build-category-style-v8.ps1') -ModResource $modRes -SkirmishResource (Join-Path $sk 'patch\resource') -InputArchive (Join-Path $Output 'skirmish-native-v7\interface.pak') -Output (Join-Path $Output 'skirmish-style-v8')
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
Copy-Item -LiteralPath (Join-Path $Output 'skirmish-style-v8\interface.pak') -Destination (Join-Path $pkg 'resource\interface.pak')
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
Write-Host "Local mod built: $pkg (do not redistribute generated files without permission)."
