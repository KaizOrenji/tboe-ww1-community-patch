param(
 [Parameter(Mandatory)][string]$GameRoot,
 [Parameter(Mandatory)][string]$WorkshopMod,
 [Parameter(Mandatory)][string]$Output,
 [Parameter(Mandatory)][string]$BlenderPath,
 [Parameter(Mandatory)][string]$ExporterRoot,
 [Parameter(Mandatory)][string]$TexconvPath,
 [string]$PythonPath,
 [string]$NodePath
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$repo=(Resolve-Path -LiteralPath $PSScriptRoot).Path.TrimEnd('\','/');$GameRoot=(Resolve-Path -LiteralPath $GameRoot).Path.TrimEnd('\','/');$WorkshopMod=(Resolve-Path -LiteralPath $WorkshopMod).Path.TrimEnd('\','/');$ExporterRoot=(Resolve-Path -LiteralPath $ExporterRoot).Path
$BlenderPath=(Resolve-Path -LiteralPath $BlenderPath).Path;$TexconvPath=(Resolve-Path -LiteralPath $TexconvPath).Path
if(!$PythonPath){$bdir=Split-Path -Parent $BlenderPath;$candidates=@(Get-ChildItem -LiteralPath $bdir -Directory | ForEach-Object {Join-Path $_.FullName 'python\bin\python.exe'} | Where-Object {Test-Path -LiteralPath $_ -PathType Leaf});if($candidates.Count-eq1){$PythonPath=$candidates[0]}else{throw 'Provide -PythonPath for an installed Python 3 interpreter (Blender bundled Python is suitable).'}}
$PythonPath=(Resolve-Path -LiteralPath $PythonPath).Path
foreach($tool in $BlenderPath,$TexconvPath,$PythonPath){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){throw "Missing tool $tool"}}
if($NodePath){$NodePath=(Resolve-Path -LiteralPath $NodePath).Path;if([IO.Path]::GetFileNameWithoutExtension($NodePath)-ne'node'){throw '-NodePath must point to node.exe'};$env:PATH=(Split-Path -Parent $NodePath)+[IO.Path]::PathSeparator+$env:PATH}
if(!(Get-Command node -ErrorAction SilentlyContinue)){throw 'Node.js is required on PATH or via -NodePath'}
$Output=[IO.Path]::GetFullPath($Output).TrimEnd('\','/')
if(Test-Path -LiteralPath $Output){throw 'Use a new private output directory'}
foreach($root in $repo,$GameRoot,$WorkshopMod){if($Output.Equals($root,[StringComparison]::OrdinalIgnoreCase)-or$Output.StartsWith($root+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Build output must be outside source checkout, original game and Workshop mod'}}
$modRes=Join-Path $WorkshopMod 'resource'
# Verify external tooling before starting the expensive native core build. No game assets are imported by this preflight.
if(!(Test-Path -LiteralPath (Join-Path $ExporterRoot 'gem2_goh_tools/vehicle_io.py') -PathType Leaf)){throw 'ExporterRoot must contain gem2_goh_tools/vehicle_io.py'}
& $PythonPath -c 'import sys; assert sys.version_info.major == 3; print(sys.version.split()[0])';if($LASTEXITCODE-ne0){throw 'Python 3 preflight failed'}
$env:WW1_GEM2_EXPORTER_ROOT=$ExporterRoot
& $BlenderPath -b --python-exit-code 1 --python-expr "import os,sys;sys.path.insert(0,os.environ['WW1_GEM2_EXPORTER_ROOT']);from gem2_goh_tools.vehicle_io import export_vehicle_folder, import_vehicle_folder;print('GEM2 toolkit import preflight passed')";if($LASTEXITCODE-ne0){throw 'Blender/GEM2 toolkit preflight failed'}
# Core creates Output/package from authorized installed archives; no existing folder is overwritten.
& (Join-Path $repo 'build.ps1') -GameRoot $GameRoot -WorkshopMod $WorkshopMod -Output $Output
$pkg=Join-Path $Output 'package';$resource=Join-Path $pkg 'resource';$work=Join-Path $Output 'release-work';[IO.Directory]::CreateDirectory($work)|Out-Null
function StageScripts([string]$source,[string]$destination,[string[]]$names){
 [IO.Directory]::CreateDirectory($destination)|Out-Null;foreach($n in $names){$f=Join-Path $source $n;if(!(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing release source script $n"};Copy-Item -LiteralPath $f -Destination (Join-Path $destination $n)}
}
function MergeOverlay([string]$path,[string[]]$entityIds,[string[]]$iconIds,[string]$stage){
 # Only generated overlay entries within the exact release scope are accepted. Preserve all prior ZIP entries.
 $iconEntries=[Collections.Generic.List[object]]::new();$ordinary=[Collections.Generic.List[object]]::new();$allowedEntity=($entityIds|ForEach-Object {[regex]::Escape($_)})-join'|';$allowedIcon=($iconIds|ForEach-Object {[regex]::Escape($_)})-join'|'
 foreach($f in Get-ChildItem -LiteralPath $path -Recurse -File | Sort-Object -CaseSensitive FullName){
  if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Unexpected overlay link $($f.Name)"};$rel=$f.FullName.Substring($path.Length+1).Replace('\','/');if($rel -match '(^|/)\.\.?(/|$)'){throw "Invalid overlay path $rel"}
  if($rel -match ('^resource/interface/scene/(unit_icon|unit_icon_small|portrait_squad)/(?:'+$allowedIcon+')(?:(?:_0[0-3])[.]tga|[.]ebm)$')){$iconEntries.Add([pscustomobject]@{Source=$f.FullName;Rel=$rel.Substring(9)});continue}
  $entityPattern='^resource/entity/-WW1/Vehicles/-(?:tank|truck)/(?:'+$allowedEntity+')/.+$'
  $isConfig=$rel -match '^resource/(?:set/dynamic_campaign/unit_research_eng[.]set|set/multiplayer/units/conquest/units_eng_ww1[.]set|set/multiplayer/units/ww1_skirmish/(?:early|mid|late)/(?:units|inf)_eng[.]set|script/multiplayer/units/eng/(?:early|mid|late)[.]eng[.]lua)$'
  $isLocale=$rel -match '^localizations/(?:default|fr|de|es|it|pl|ru|ua|tr|ch)/interface/text/desc/[^/]+\.(?:po|pot)$'
  $isEntity=$rel -match $entityPattern
  if(!$isConfig-and!$isLocale-and!$isEntity){throw "Unexpected $stage overlay path $rel"}
  $dst=Join-Path $pkg ($rel.Replace('/','\'));if(!$dst.StartsWith($pkg+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Overlay escaped package'}
  if($isConfig-and !(Test-Path -LiteralPath $dst)){throw "Missing generated core file $rel"};if(!$isConfig-and(Test-Path -LiteralPath $dst)){throw "Unexpected $stage file collision $rel"};$ordinary.Add([pscustomobject]@{Source=$f.FullName;Destination=$dst;Override=$isConfig})
 }
 if($iconEntries.Count-ne($iconIds.Count*15)){throw "Unexpected $stage icon entry count $($iconEntries.Count)"}
 $archivePath=Join-Path $resource 'interface.pak';$old=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal);$arc=[IO.Compression.ZipFile]::OpenRead($archivePath)
 try{foreach($e in $arc.Entries){if(!$old.TryAdd($e.FullName,"$($e.Crc32):$($e.Length)")){throw 'Duplicate existing archive path'}};foreach($i in $iconEntries){if($old.ContainsKey($i.Rel)){throw "Unexpected $stage native icon collision $($i.Rel)"}}}finally{$arc.Dispose()}
 foreach($f in $ordinary){[IO.Directory]::CreateDirectory((Split-Path -Parent $f.Destination))|Out-Null;[IO.File]::Copy($f.Source,$f.Destination,[bool]$f.Override)}
 $arc=[IO.Compression.ZipFile]::Open($archivePath,[IO.Compression.ZipArchiveMode]::Update)
 try{foreach($i in $iconEntries){$e=$arc.CreateEntry($i.Rel,[IO.Compression.CompressionLevel]::Fastest);$dst=$e.Open();$src=[IO.File]::OpenRead($i.Source);try{$src.CopyTo($dst)}finally{$src.Dispose();$dst.Dispose()}}}finally{$arc.Dispose()}
 $arc=[IO.Compression.ZipFile]::OpenRead($archivePath);try{foreach($e in $arc.Entries){if($old.ContainsKey($e.FullName)-and$old[$e.FullName]-cne"$($e.Crc32):$($e.Length)"){throw "Previous archive entry changed $($e.FullName)"}};if($arc.Entries.Count-ne($old.Count+$iconEntries.Count)){throw 'Archive entry count changed unexpectedly'};foreach($i in $iconEntries){if(!$arc.GetEntry($i.Rel)){throw "Missing new native icon $($i.Rel)"}}}finally{$arc.Dispose()}
 Write-Host "$stage merged: $($ordinary.Count) catalog/entity/locale files, $($iconEntries.Count) native icon aliases; prior archive entries unchanged."
}
# Exact native British Mark IV cosmetic skin first, so later research coordinates are checked against the effective release core.
$mk4=Join-Path $work 'markiv';StageScripts (Join-Path $repo 'optional/markiv-native-skin-v19') $mk4 @('Build-MarkIVNativeSkin.ps1','create-markiv-skin-art.py','check-markiv-art.py','Build-StrictMarkIVCatalog.ps1','Build-StrictMarkIVOverlay.ps1','Build-RenderedVehicleIcons.ps1')
& (Join-Path $mk4 'Build-MarkIVNativeSkin.ps1') -ModResource $modRes -PythonPath $PythonPath -TexconvPath $TexconvPath -BlenderPath $BlenderPath -ExporterRoot $ExporterRoot
$mk4Overlay=Join-Path $work 'markiv-overlay';& (Join-Path $mk4 'Build-StrictMarkIVOverlay.ps1') -EffectiveResource $resource -ModResource $modRes -ArtRoot $mk4 -Output $mk4Overlay
MergeOverlay (Join-Path $mk4Overlay 'patch') @('ww1polish_markiv_british') @('ww1polish_markiv_british') 'Mark IV exact-native cosmetic'
# Historical Mark II visual recreation with native Mark I gameplay.
$mk2=Join-Path $work 'markii';StageScripts (Join-Path $repo 'optional/markii-refined-v20') $mk2 @('Build-RefinedMarkIIArt.ps1','Paint-MarkII-Historical.ps1','Render-Refined.py','Build-MarkIIRefinedCatalogV20.ps1','Build-RenderedVehicleIcons.ps1')
& (Join-Path $mk2 'Build-RefinedMarkIIArt.ps1') -ModResource $modRes -TexconvPath $TexconvPath -BlenderPath $BlenderPath -ExporterRoot $ExporterRoot
$mk2Overlay=Join-Path $work 'markii-overlay';& (Join-Path $mk2 'Build-MarkIIRefinedCatalogV20.ps1') -PackageRoot $pkg -ModResource $modRes -VisualRoot (Join-Path $mk2 'native-refined') -RenderPath (Join-Path $mk2 'markii-refined-threequarter.png') -IconBuilder (Join-Path $mk2 'Build-RenderedVehicleIcons.ps1') -Output $mk2Overlay
MergeOverlay (Join-Path $mk2Overlay 'patch') @('ww1polish_markii_female') @('ww1polish_markii_female') 'Mark II refined historical visual'
# Two revised British high-fidelity transport display models, using the separate V20 catalog generator.
$uk=Join-Path $work 'uk-hifi';StageScripts (Join-Path $repo 'optional/uk-logistics-hifi-v20') $uk @('Build-LogisticsArt.ps1','inspect.py','create.py','check.py','Build-LogisticsUKHiFiV20.ps1')
& (Join-Path $uk 'Build-LogisticsArt.ps1') -ModRoot $WorkshopMod -BlenderPath $BlenderPath -ExporterRoot $ExporterRoot
$ukOverlay=Join-Path $work 'uk-overlay';& (Join-Path $uk 'Build-LogisticsUKHiFiV20.ps1') -ModRoot $WorkshopMod -PackageRoot $pkg -ArtRoot $uk -IconBuilder (Join-Path $mk2 'Build-RenderedVehicleIcons.ps1') -OutputRoot $ukOverlay
MergeOverlay (Join-Path $ukOverlay 'patch') @('ww1polish_fwd_type_b','ww1polish_peerless_lorry') @('ww1polish_fwd_type_b','ww1polish_peerless_lorry','squad_ww1polish_fwd_type_b_con(eng)','squad_ww1polish_peerless_lorry_con(eng)') 'Revised British logistics'
& (Join-Path $repo 'scripts/validate-release.ps1') -PackageRoot $pkg -Report (Join-Path $Output 'release-validation.json')
Write-Host "Integrated local release ready: $pkg (one submod; do not redistribute generated local assets without permission). No install or game launch performed."
