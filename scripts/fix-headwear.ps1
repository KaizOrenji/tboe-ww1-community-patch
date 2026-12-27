
param([Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$GameResource,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$id='cap_fra_kepi_officer_legion'
$item='set/stuff/head/'+$id
$inventory=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity\-WW1\-inventory.pak'))
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'set.pak'))
$game=[IO.Compression.ZipFile]::OpenRead((Join-Path $GameResource 'gamelogic.pak'))
try{
 $entity=$inventory.GetEntry('-inventory/-equipment/head/-gwr/'+$id+'/'+$id+'.def')
 if(!$entity){throw "Missing upstream entity: $id"}
 if($set.GetEntry($item) -or $game.GetEntry($item)){Write-Host "Existing headwear declaration; no fix necessary.";return}
 if(!$set.GetEntry('set/stuff/head/cap_fra_kepi_officer_colonial')){throw 'Expected comparable upstream declaration not found'}
 $path=Join-Path $Output ('resource\'+($item.Replace('/','\')))
 [IO.Directory]::CreateDirectory((Split-Path -Parent $path))|Out-Null
 $lines=@('{from "pattern light_headgear"',('    {entity "'+$id+'"}'),'    {desc "French Foreign Legion officer kepi"}','}')
 [IO.File]::WriteAllLines($path,$lines,[Text.UTF8Encoding]::new($false))
 Write-Host "Generated independent declaration for missing headwear: $id"
}finally{$inventory.Dispose();$set.Dispose();$game.Dispose()}
