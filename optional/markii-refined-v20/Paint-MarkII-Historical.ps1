param([Parameter(Mandatory)][string]$BaseImage,[Parameter(Mandatory)][string]$OutputImage)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.Drawing
# Historic painted lettering only; glyphs newly drawn, no copied reference image pixels.
$src=[Drawing.Bitmap]::new($BaseImage); $dest=[Drawing.Bitmap]::new($src.Width,$src.Height,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g=[Drawing.Graphics]::FromImage($dest);$g.DrawImageUnscaled($src,0,0);$g.Dispose();$src.Dispose()
function Draw-GlyphBlock($w,$h,$lines,$fonts,$centers,$rotation,$cx,$cy){
 $mask=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$mg=[Drawing.Graphics]::FromImage($mask);$mg.Clear([Drawing.Color]::Transparent);$mg.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
 $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(225,213,207,189));$format=[Drawing.StringFormat]::new();$format.Alignment=[Drawing.StringAlignment]::Center;$format.LineAlignment=[Drawing.StringAlignment]::Center
 for($i=0;$i-lt$lines.Count;$i++){$font=[Drawing.Font]::new('Arial Narrow',[float]$fonts[$i],[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel);$rect=[Drawing.RectangleF]::new(0,[float]($centers[$i]-$fonts[$i]*.75),[float]$w,[float]($fonts[$i]*1.5));$mg.DrawString($lines[$i],$font,$brush,$rect,$format);$font.Dispose()}
 $format.Dispose();$brush.Dispose();$mg.Dispose();$mask.RotateFlip($rotation)
 # Gently blend each glyph with native aged paint; no changes elsewhere.
 $rng=[Random]::new(1917);$startX=[int]($cx-$mask.Width/2);$startY=[int]($cy-$mask.Height/2)
 for($y=0;$y-lt$mask.Height;$y++){for($x=0;$x-lt$mask.Width;$x++){$a=$mask.GetPixel($x,$y);if(!$a.A){continue};$px=$startX+$x;$py=$startY+$y;if($px-lt0-or$py-lt0-or$px-ge$dest.Width-or$py-ge$dest.Height){throw 'Glyph outside target texture'};$base=$dest.GetPixel($px,$py);$wear=if($rng.NextDouble()-lt.05){.36}else{.86};$alpha=$a.A/255*$wear;$r=[int]([Math]::Round($base.R*(1-$alpha)+$a.R*$alpha));$gr=[int]([Math]::Round($base.G*(1-$alpha)+$a.G*$alpha));$b=[int]([Math]::Round($base.B*(1-$alpha)+$a.B*$alpha));$dest.SetPixel($px,$py,[Drawing.Color]::FromArgb($base.A,$r,$gr,$b))}}
 $mask.Dispose()
}
# UV sampled from the exterior display only. Side is rotated by atlas placement.
Draw-GlyphBlock 176 142 @('F53','THE','FLYING','SCOTSMAN') @(65,18,18,18) @(38,81,101,121) ([Drawing.RotateFlipType]::Rotate180FlipNone) 704 293
# Front upper marking, observed on museum vehicle 285. Same painted appearance.
Draw-GlyphBlock 72 30 @('285') @(28) @(15) ([Drawing.RotateFlipType]::Rotate90FlipNone) 579 636
$dest.Save($OutputImage,[Drawing.Imaging.ImageFormat]::Png);$dest.Dispose()
