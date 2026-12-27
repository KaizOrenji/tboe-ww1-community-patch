param([Parameter(Mandatory)][string]$RenderPath,[Parameter(Mandatory)][string[]]$Ids,[Parameter(Mandatory)][string]$OutputResource)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$img=[Drawing.Bitmap]::new((Resolve-Path -LiteralPath $RenderPath).Path)
$x0=$img.Width;$x1=0;$y0=$img.Height;$y1=0
for($y=0;$y -lt $img.Height;$y++){for($x=0;$x -lt $img.Width;$x++){if($img.GetPixel($x,$y).A -gt 15){$x0=[Math]::Min($x0,$x);$x1=[Math]::Max($x1,$x);$y0=[Math]::Min($y0,$y);$y1=[Math]::Max($y1,$y)}}}
if($x1 -le $x0 -or $y1 -le $y0){throw 'Transparent render missing'}
$rect=[Drawing.Rectangle]::new($x0,$y0,$x1-$x0+1,$y1-$y0+1)
$srcImage=$img.Clone($rect,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$img.Dispose()
function EncodeTga([Drawing.Bitmap]$im){
 $w=$im.Width;$h=$im.Height;$b=[byte[]]::new(44+4*$w*$h);$b[2]=2
 [Array]::Copy([BitConverter]::GetBytes([uint16]$w),0,$b,12,2)
 [Array]::Copy([BitConverter]::GetBytes([uint16]$h),0,$b,14,2)
 $b[16]=32;$b[17]=8
 $l=$im.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 try{for($y=0;$y -lt $h;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($l.Scan0,$y*$l.Stride),$b,18+($h-1-$y)*$w*4,$w*4)}}finally{$im.UnlockBits($l)}
 $footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);return ,$b
}
$dims=@{unit_icon=@(144,72);unit_icon_small=@(112,48);portrait_squad=@(112,140)}
foreach($d in $dims.Keys){
 $w=$dims[$d][0];$h=$dims[$d][1];$path=Join-Path $OutputResource ("interface/scene/"+$d);[IO.Directory]::CreateDirectory($path)|Out-Null
 foreach($id in $Ids){
  if($id -notmatch '^[a-zA-Z0-9_()\-]+$'){throw "Unexpected icon identifier $id"}
  $lines=@('{bitmap')
  foreach($state in 0..3){
   $im=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($im)
   $bg=@(26,33,19,24)[$state];$g.Clear([Drawing.Color]::FromArgb($bg,$bg-2,$bg-5));$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
   $ratio=[Math]::Min(($w-5)/$srcImage.Width,($h-5)/$srcImage.Height);$dw=[int]($ratio*$srcImage.Width);$dh=[int]($ratio*$srcImage.Height)
   $attr=[Drawing.Imaging.ImageAttributes]::new();$matrix=[Drawing.Imaging.ColorMatrix]::new();$gain=[single]@(1.25,1.4,1.05,1.15)[$state];$matrix.Matrix00=$gain;$matrix.Matrix11=$gain;$matrix.Matrix22=$gain
   $attr.SetColorMatrix($matrix)
   $g.DrawImage($srcImage,[Drawing.Rectangle]::new([int](($w-$dw)/2),[int](($h-$dh)/2),$dw,$dh),0,0,$srcImage.Width,$srcImage.Height,[Drawing.GraphicsUnit]::Pixel,$attr)
   $attr.Dispose();$g.Dispose();$name="$($id)_$($state.ToString('00')).tga";[IO.File]::WriteAllBytes((Join-Path $path $name),(EncodeTga $im));$im.Dispose();$lines+=(' {frame "'+$name+'"}')
  }
  $lines+='}';[IO.File]::WriteAllText((Join-Path $path ($id+'.ebm')),($lines -join [Environment]::NewLine),[Text.UTF8Encoding]::new($false))
 }
}
$srcImage.Dispose();Write-Output ("Native vehicle art: "+$Ids.Count+" IDs, "+($Ids.Count*12)+" TGA frames")
