param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$BlenderPath,[Parameter(Mandatory=$true)][string]$ExporterRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$env:WW1_GEM2_EXPORTER_ROOT=(Resolve-Path $ExporterRoot).Path
$zip=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'))
try{foreach($key in @('berliet','austro_daimler_zugwagen_m12')){ $dest=Join-Path $PSScriptRoot ('donors/'+$key); [IO.Directory]::CreateDirectory($dest)|Out-Null;foreach($e in ($zip.Entries|Where-Object FullName -Match ('^Vehicles/-truck/'+$key+'/[^/]+$'))){[IO.Compression.ZipFileExtensions]::ExtractToFile($e,(Join-Path $dest $e.Name),$true)}}}finally{$zip.Dispose()}
foreach($script in @('inspect.py','create.py','check.py')){& $BlenderPath -b --python (Join-Path $PSScriptRoot $script) --python-exit-code 1;if($LASTEXITCODE -ne 0){throw "Blender step failed: $script ($LASTEXITCODE)"}}