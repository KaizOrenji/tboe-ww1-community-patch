param([Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$TexconvPath,[Parameter(Mandatory)][string]$BlenderPath,[Parameter(Mandatory)][string]$ExporterRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
# Run only from a new private scratch copy of the source; never from an original game/Workshop directory or public checkout.
$root=$PSScriptRoot;$source=Join-Path $root 'native-source';$visual=Join-Path $root 'native-refined';if((Test-Path $source)-or(Test-Path $visual)){throw 'Use fresh local scratch directories'}
[IO.Directory]::CreateDirectory($source)|Out-Null;[IO.Directory]::CreateDirectory($visual)|Out-Null;$env:WW1_GEM2_EXPORTER_ROOT=(Resolve-Path -LiteralPath $ExporterRoot).Path
$archive=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity/-WW1/Vehicles.pak'))
try{$prefix='Vehicles/-tank/mark_i_female/';$entries=@($archive.Entries|Where-Object {$_.FullName.StartsWith($prefix,[StringComparison]::Ordinal)-and $_.Name -and $_.FullName.Substring($prefix.Length)-notmatch '/' });if(!$entries.Count){throw 'Missing exact native cosmetic donor'};foreach($e in $entries){[IO.Compression.ZipFileExtensions]::ExtractToFile($e,(Join-Path $source $e.Name),$false)}}finally{$archive.Dispose()}
$utf8=[Text.UTF8Encoding]::new($false,$true);$donor='mark_i_female';$id='ww1polish_markii_female';$diff='mark_i_female_body01_am.dds'
$nativeMdl=[IO.File]::ReadAllText((Join-Path $source ($donor+'.mdl')),$utf8)
# Historical artistic display-only adjustment: remove only the six audited render references, not source meshes, collision, or game behavior.
$names=@('tank_chassis_01_group_0_3.ply','tank_chassis_01_group_0_31.ply','wheell00.ply','wheell01.ply','detail1.ply','tank_grille_group_0_2.ply')
$regex='(?m)^[ \t]*\{VolumeView "(?:'+(($names|ForEach-Object {[regex]::Escape($_)}) -join '|')+')"\}\r?\n'
if([regex]::Matches($nativeMdl,$regex).Count-ne6){throw 'Native cosmetic donor display declarations differ from audited input'}
$newMdl=[regex]::Replace($nativeMdl,$regex,'');[IO.File]::WriteAllText((Join-Path $visual ($id+'.mdl')),$newMdl,$utf8)
$nativeDef=[IO.File]::ReadAllText((Join-Path $source ($donor+'.def')),$utf8);$newDef=$nativeDef.Replace($donor+'.mdl',$id+'.mdl');if($newDef.Replace($id+'.mdl',$donor+'.mdl')-cne$nativeDef){throw 'Unexpected native definition mutation'};[IO.File]::WriteAllText((Join-Path $visual ($id+'.def')),$newDef,$utf8)
foreach($f in Get-ChildItem $source -File){if($f.Extension-in '.mdl','.def'){continue};[IO.File]::Copy($f.FullName,(Join-Path $visual $f.Name),$false)}
# Convert only the local native diffuse texture to PNG, paint original historical glyphs, then restore exact DXT1 layout.
& $TexconvPath -ft png -m 1 -y -o $root (Join-Path $source $diff);if($LASTEXITCODE-ne0){throw 'DDS diffuse decode failed'}
$base=Join-Path $root 'mark_i_female_body01_am.png';$painted=Join-Path $root 'markii_female_body01_f53.png';& (Join-Path $root 'Paint-MarkII-Historical.ps1') -BaseImage $base -OutputImage $painted
& $TexconvPath -f BC1_UNORM -m 0 -y -o $root $painted;if($LASTEXITCODE-ne0){throw 'DDS diffuse encode failed'}
$paintedDDS=Join-Path $root 'markii_female_body01_f53.dds';$before=[IO.File]::ReadAllBytes((Join-Path $source $diff));$after=[IO.File]::ReadAllBytes($paintedDDS)
if($before.Length-ne$after.Length-or[Text.Encoding]::ASCII.GetString($before,84,4)-ne'DXT1'-or[Text.Encoding]::ASCII.GetString($after,84,4)-ne'DXT1'){throw 'Native diffuse layout differs'};foreach($offset in 12,16,28){if([BitConverter]::ToUInt32($before,$offset)-ne[BitConverter]::ToUInt32($after,$offset)){throw 'Native diffuse dimensions/mips differ'}}
Copy-Item -LiteralPath $paintedDDS -Destination (Join-Path $visual $diff) -Force
$checked=0;foreach($f in Get-ChildItem $source -File){if($f.Extension-in '.mdl','.def' -or $f.Name-eq$diff){continue};if((Get-FileHash $f.FullName).Hash-ne(Get-FileHash (Join-Path $visual $f.Name)).Hash){throw "Original native dependency changed $($f.Name)"};$checked++};if($checked-ne118){throw 'Native dependency count differs from audited source'}
& $BlenderPath -b --python-exit-code 1 --python (Join-Path $root 'Render-Refined.py');if($LASTEXITCODE-ne0){throw 'Native visual reimport/preview failed'}
[pscustomobject]@{HistoricalVisualRecreation=$true;NativeMarkIGameplayUnchanged=$true;NativeDependenciesVerified=$checked;OnlyDisplayAttachmentsRemoved=6;OriginalDiffuseDimensionsAndMipsVerified=1;LocalOnly=$true}|ConvertTo-Json|Set-Content (Join-Path $root 'refined-art-validation.json') -Encoding utf8
