param([Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'entity\-WW1\Vehicles.pak'))
$report=@()
try {
 foreach($e in $z.Entries) {
  if($e.Length -ne 144 -or -not $e.FullName.EndsWith('.dds',[StringComparison]::OrdinalIgnoreCase)){continue}
  $s=$e.Open(); try {$ms=[IO.MemoryStream]::new();$s.CopyTo($ms);$b=$ms.ToArray()} finally {$s.Dispose()}
  if([Text.Encoding]::ASCII.GetString($b,0,4) -ne 'DDS ' -or [Text.Encoding]::ASCII.GetString($b,84,4) -ne 'DXT5' -or [BitConverter]::ToInt32($b,12) -ne 1 -or [BitConverter]::ToInt32($b,16) -ne 1){continue}
  # For these original 1x1 textures the alpha and colour indices repeat uniformly in their 4x4 BC3 block. Preserve that existing block byte-for-byte; only repair the invalid width/height.
  $alpha=[uint64]0; for($i=0;$i -lt 6;$i++){$alpha=$alpha -bor (([uint64]$b[130+$i]) -shl (8*$i))}
  $color=[BitConverter]::ToUInt32($b,140); $uniform=$true
  for($i=1;$i -lt 16;$i++){if((($alpha -shr (3*$i)) -band 7) -ne ($alpha -band 7) -or (($color -shr (2*$i)) -band 3) -ne ($color -band 3)){$uniform=$false;break}}
  if(-not $uniform){throw "Nonuniform block: $($e.FullName)"}
  $orig=[Convert]::ToHexString($b[128..143]); [Array]::Copy([BitConverter]::GetBytes([int]4),0,$b,12,4);[Array]::Copy([BitConverter]::GetBytes([int]4),0,$b,16,4)
  if([Convert]::ToHexString($b[128..143]) -ne $orig){throw 'Payload changed'}
  $relative='resource\entity\-WW1\'+($e.FullName.Replace('/','\'))
  $path=Join-Path $Output $relative; [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))|Out-Null; [IO.File]::WriteAllBytes($path,$b)
  $report += $relative
 }
} finally {$z.Dispose()}
if($report.Count -ne 12){throw "Expected 12 confirmed affected assets, got $($report.Count)"}
$report | ForEach-Object {"Fixed $_"}
