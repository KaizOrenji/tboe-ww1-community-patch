param([Parameter(Mandatory)][string]$ModRoot,[Parameter(Mandatory)][string]$BlenderPath,[Parameter(Mandatory)][string]$ExporterRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem
$env:WW1_GEM2_EXPORTER_ROOT=(Resolve-Path -LiteralPath $ExporterRoot).Path
# Execute ONLY in a new private scratch directory on an authorized local installation.
$z=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'))
try{foreach($m in @(@('fordt-truck','fordt-source'),@('fiat15','fiat15-ambulance-source'))){$asset=$m[0];$dest=Join-Path $PSScriptRoot $m[1];if(Test-Path (Join-Path $dest ($asset+'.def'))){throw "Use fresh scratch donor folder $dest"};[IO.Directory]::CreateDirectory($dest)|Out-Null;foreach($e in $z.Entries|Where-Object FullName -Match ('^Vehicles/-truck/'+[regex]::Escape($asset)+'/[^/]+$')){[IO.Compression.ZipFileExtensions]::ExtractToFile($e,(Join-Path $dest $e.Name),$false)}}}finally{$z.Dispose()}
foreach($script in @('inspect-fordt.py','create-ambulance-art.py','check-ambulance-export.py','fiat15-ambulance-inspect.py','fiat15-ambulance-create.py','fiat15-ambulance-check.py','render-fiat15-transparent.py')){& $BlenderPath -b --python (Join-Path $PSScriptRoot $script) --python-exit-code 1;if($LASTEXITCODE-ne0){throw "Blender step failed: $script ($LASTEXITCODE)"}}
