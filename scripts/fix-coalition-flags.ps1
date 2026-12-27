param([Parameter(Mandatory)][string]$ModResource,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
$zip=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModResource 'interface.pak'))
try {
 function Read-Bytes($name) {
  $e=$zip.GetEntry("interface/pages/multi/$name");if(!$e){throw "Missing historical flag: $name"}
  $m=[IO.MemoryStream]::new();$s=$e.Open();try{$s.CopyTo($m);return ,$m.ToArray()}finally{$s.Dispose();$m.Dispose()}
 }
 $native=Read-Bytes 'flag_allies.tga'
 if($native.Length -ne 3244 -or $native[2] -ne 2 -or $native[12] -ne 40 -or $native[14] -ne 20 -or $native[16] -ne 32){throw 'Unexpected native flag TGA format'}
 $teams=@{entente=@('fra','eng','rus','bel','ita','srb');central_powers=@('ger','aus','bul','tur')}
 $dst=Join-Path $Output 'resource/interface/pages/multi';[IO.Directory]::CreateDirectory($dst)|Out-Null
 foreach($key in $teams.Keys) {
  $tags=$teams[$key];$columns=$tags.Count/2
  $bmp=[Drawing.Bitmap]::new(40,20,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp);$g.Clear([Drawing.Color]::FromArgb(255,17,14,10));$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  try {
   for($i=0;$i -lt $tags.Count;$i++){
    $bytes=Read-Bytes ('flag_'+$tags[$i]+'.png');$mem=[IO.MemoryStream]::new($bytes);$img=[Drawing.Image]::FromStream($mem)
    $col=$i%$columns;$row=[math]::Floor($i/$columns);$x=[int][math]::Floor(40*$col/$columns);$x2=[int][math]::Floor(40*($col+1)/$columns);$y=$row*10
    try{$g.DrawImage($img,[Drawing.Rectangle]::new($x,$y,$x2-$x,10))}finally{$img.Dispose();$mem.Dispose()}
   }
  }finally{$g.Dispose()}
  # Copy the exact native TGA header/footer; bottom-origin BGRA 32-bit.
  $tga=[byte[]]$native.Clone();$idx=18
  for($y=19;$y -ge 0;$y--){for($x=0;$x -lt 40;$x++){$c=$bmp.GetPixel($x,$y);$tga[$idx++]=$c.B;$tga[$idx++]=$c.G;$tga[$idx++]=$c.R;$tga[$idx++]=$c.A}}
  [IO.File]::WriteAllBytes((Join-Path $dst ("flag_"+$key+".tga")),$tga)
  $bmp.Save((Join-Path $dst ("flag_"+$key+".png")),[Drawing.Imaging.ImageFormat]::Png);$bmp.Dispose()
  Write-Output ("WW1 coalition: "+$key+" -> "+($tags -join ', '))
 }
}finally{$zip.Dispose()}
