param([Parameter(Mandatory)][string]$Package)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$resolved=(Resolve-Path -LiteralPath $Package).Path
if(!(Test-Path -LiteralPath (Join-Path $resolved 'mod.info') -PathType Leaf)){throw 'Expected a mod package root containing mod.info'}
$files=@(Get-ChildItem -LiteralPath $resolved -Recurse -File)
$archives=0
$unsafe=0
function IsActionPath([string]$Name){
 $n=$Name.Replace('\','/')
 return ($n -match '(?i)(^|/)interface/action/' -or $n -match '(?i)^action/' -or $n -match '(?i)(^|/)fortify\.set$')
}
foreach($file in $files){
 $relative=$file.FullName.Substring($resolved.Length).TrimStart('\','/')
 if(IsActionPath $relative){$unsafe++}
 if($file.Extension -ieq '.pak'){
  $archives++
  $zip=[IO.Compression.ZipFile]::OpenRead($file.FullName)
  try{foreach($entry in $zip.Entries){if(IsActionPath $entry.FullName){$unsafe++}}}finally{$zip.Dispose()}
 }
}
$result=[ordered]@{packageFiles=$files.Count;archivesScanned=$archives;actionOverridePaths=$unsafe;pass=($unsafe -eq 0);scope='Community package only; no engine registry capacity inferred. Any action override needs separate review.'}
$result|ConvertTo-Json
if($unsafe -ne 0){exit 1}
