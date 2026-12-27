param([Parameter(Mandatory)][string]$InputPackage,[Parameter(Mandatory)][string]$SourceResource,[Parameter(Mandatory)][string]$OutputOverlay)
$ErrorActionPreference='Stop';$UTF8=[Text.UTF8Encoding]::new($false)
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
$id='putilov-garfld_red';$sibling='ostin-putilovets_ria'
function ReadInput([string]$r){[IO.File]::ReadAllText((Join-Path $InputPackage $r))}
function W([string]$r,[string]$t){$p=Join-Path $OutputOverlay $r;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($p))|Out-Null;[IO.File]::WriteAllText($p,$t,$UTF8)}
function WB([string]$r,[byte[]]$b){$p=Join-Path $OutputOverlay $r;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($p))|Out-Null;[IO.File]::WriteAllBytes($p,$b)}
function ReadZip($e){if(!$e){throw 'Missing source archive member'};$r=[IO.StreamReader]::new($e.Open());try{$r.ReadToEnd()}finally{$r.Dispose()}}
$con='resource/set/multiplayer/units/conquest/units_rus_ww1.set';$research='resource/set/dynamic_campaign/unit_research_rus.set';$late='resource/set/multiplayer/units/ww1_skirmish/late/units_rus.set';$early='resource/set/multiplayer/units/ww1_skirmish/early/units_rus.set';$lateInf='resource/set/multiplayer/units/ww1_skirmish/late/inf_rus.set';$earlyInf='resource/set/multiplayer/units/ww1_skirmish/early/inf_rus.set';$conInf='resource/set/multiplayer/units/conquest/inf_rus_ww1.set'
$c=ReadInput $con;$r=ReadInput $research;$s=ReadInput $late;$i=ReadInput $lateInf;$ci=ReadInput $conInf;$se=ReadInput $early;$ei=ReadInput $earlyInf
foreach($data in @($c,$r,$s)){if($data.Contains('"'+$id+'"')){throw 'Duplicate native Garford ID'}}
$veh=[IO.Compression.ZipFile]::OpenRead((Join-Path $SourceResource 'entity/-WW1/Vehicles.pak'))
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $SourceResource 'set.pak'))
$icons=[IO.Compression.ZipFile]::OpenRead((Join-Path $SourceResource 'interface.pak'))
try{
 $prefix='Vehicles/-btr/putilov-garfld_red/'
 $d=ReadZip $veh.GetEntry($prefix+$id+'.def');if(!$veh.GetEntry($prefix+'putilov-garfld.mdl')){throw 'Missing native model'}
 $seats=[regex]::Matches($d,'(?m)^\s*\("crew_human"[^\r\n]*group\(crew\)').Count;if($seats -ne 6){throw 'Unexpected native game crew slot structure'}
 foreach($breed in 'rus_motor_crew','rus_motor_crew_nco'){if(!$set.GetEntry("set/breed/mp/rus/1917/$breed.set")){throw "Missing native 1917 breed $breed"};if($ci -notmatch ('(?m)^\{"mp/rus/1917/'+$breed+'"')){throw "Missing native Conquest declaration $breed"}}
 if($i -notmatch '(?m)^\{"mp/rus/1917/rus_motor_crew"'){throw 'Missing late driver crew declaration'}
 $nativeCon=[regex]::Match($c,'(?ms)^\{"'+[regex]::Escape($sibling)+'"[^\S\r\n]*\r?\n\s*\("vehicle2"[^\r\n]*\)[^\S\r\n]*\r?\n\s*\{cost \d+\}[^\S\r\n]*\r?\n\s*\}');if(!$nativeCon.Success){throw 'Nearest native Conquest game purchase row missing'}
 $conRow=$nativeCon.Value.Replace('"'+$sibling+'"','"'+$id+'"').Replace('period(1915)','period(1917)').Replace('min_stage(15)','min_stage(31)').Replace('crew1(rus_motor_crew:2)','crew1(rus_motor_crew:5)')
 $nativeSk=[regex]::Match($se,'(?ms)^\{"'+[regex]::Escape($sibling)+'"[^\S\r\n]*\r?\n.*?^\}');if(!$nativeSk.Success -or $nativeSk.Value -notmatch '\{button "vehicles2"\}'){throw 'Nearest V15 Skirmish armored purchase row missing'}
 $skRow=$nativeSk.Value.Replace('"'+$sibling+'"','"'+$id+'"').Replace('mp/rus/1915/','mp/rus/1917/').Replace('rus_motor_crew:2','rus_motor_crew:5').Replace('all rus early vehicle','all rus late vehicle')
 if($i -notmatch '(?m)^\{"mp/rus/1917/rus_motor_crew_nco"'){
  $nativeNco=[regex]::Match($ei,'(?m)^\{"mp/rus/1915/rus_motor_crew_nco"[^\r\n]*\}');if(!$nativeNco.Success){throw 'Missing native Skirmish NCO price/category template'}
  $nco=$nativeNco.Value.Replace('1915','1917').Replace('early rus','late rus');$i=$i.TrimEnd()+"`r`n`r`n$nco`r`n"
 }
 $anchor=[regex]::Match($r,'(?m)^\{"'+[regex]::Escape($sibling)+'"[^\r\n]*position\s+\d+\s+(\d+)\}');if(!$anchor.Success){throw 'Missing neighbouring Armour research node'};$y=[int]$anchor.Groups[1].Value;$x=12;if($r -match "\bposition\s+$x\s+$y\}"){throw 'Research grid slot occupied'}
 $researchRow="{`"$id`" requires `"$sibling reinforcement_stage_5`" costs 3 position $x $y}`r`n"
 $r=$r.Insert($anchor.Index+$anchor.Length,"`r`n$researchRow")
 W $con ($c.TrimEnd()+"`r`n`r`n$conRow`r`n");W $research $r;W $late ($s.TrimEnd()+"`r`n`r`n$skRow`r`n");W $lateInf $i
 $aiLate='resource/script/multiplayer/units/rus/late.rus.lua';$aiEarly='resource/script/multiplayer/units/rus/early.rus.lua';$al=ReadInput $aiLate;$ae=ReadInput $aiEarly
 if($al -match ('unit\s*=\s*"'+[regex]::Escape($id)+'"')){throw 'Duplicate late AI catalog entry'}
 $aiTemplate=[regex]::Match($ae,'(?m)^\s*\{\s*priority\s*=\s*[^\r\n]*unit\s*=\s*"'+[regex]::Escape($sibling)+'"\s*\},');if(!$aiTemplate.Success){throw 'Missing native sibling AI purchase row'}
 $aiRow=$aiTemplate.Value.Trim().Replace('"'+$sibling+'"','"'+$id+'"');$close=[regex]::Match($al,'(?m)^\s*\}\s*\}\s*\r?$');if(!$close.Success){throw 'Unable to find native late AI roster closing table'}
 $al=$al.Insert($close.Index,"    $aiRow`r`n");W $aiLate $al
 $dims=[ordered]@{portrait_squad=@(112,140);unit_icon=@(144,72);unit_icon_small=@(112,48)}
 foreach($folder in $dims.Keys){$w=[int]$dims[$folder][0];$h=[int]$dims[$folder][1];$sourceFolder=if($folder -eq 'unit_icon_small'){$folder}else{'unit_icon'};$dest="resource/interface/scene/$folder/";$ebm="{bitmap`r`n"
  for($k=0;$k -lt 4;$k++){$stem=('{0}_{1:00}' -f $id,$k);$e=$icons.GetEntry("interface/scene/$sourceFolder/$stem.png");if(!$e){throw "Missing exact native icon $sourceFolder/$stem"};$stream=$e.Open();$ms=[IO.MemoryStream]::new();$stream.CopyTo($ms);$ms.Position=0;$img=[Drawing.Image]::FromStream($ms,$true,$true);$bmp=[Drawing.Bitmap]::new($w,$h,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$g=[Drawing.Graphics]::FromImage($bmp);try{$g.Clear([Drawing.Color]::FromArgb(0,0,0,0));$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$scale=[Math]::Min($w/$img.Width,$h/$img.Height);$dw=[int]($scale*$img.Width);$dh=[int]($scale*$img.Height);$g.DrawImage($img,[int](($w-$dw)/2),[int](($h-$dh)/2),$dw,$dh)}finally{$g.Dispose();$img.Dispose();$ms.Dispose();$stream.Dispose()};$b=[byte[]]::new(18+$w*$h*4+26);$b[2]=2;$b[12]=($w -band 255);$b[13]=($w -shr 8);$b[14]=($h -band 255);$b[15]=($h -shr 8);$b[16]=32;$b[17]=8;$dl=$bmp.LockBits([Drawing.Rectangle]::new(0,0,$w,$h),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb);try{for($y0=0;$y0 -lt $h;$y0++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($dl.Scan0,$y0*$dl.Stride),$b,18+($h-1-$y0)*$w*4,$w*4)}}finally{$bmp.UnlockBits($dl);$bmp.Dispose()};$footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);WB ($dest+$stem+'.tga') $b;$ebm+=" {frame `"$stem.tga`"}`r`n"};$ebm+="}`r`n";W ($dest+$id+'.ebm') $ebm
 }
 $labels=@{default='Garford-Putilov - Sokol (1917)';fr='Garford-Putilov - Sokol (1917)';de='Garford-Putilow - Sokol (1917)';es='Garford-Putilov - Sokol (1917)';it='Garford-Putilov - Sokol (1917)';pl='Garford-Putiłow - Sokoł (1917)';ru='Гарфорд-Путилов - Сокол (1917)';ua='Гарфорд-Путілов - Сокіл (1917)';tr='Garford-Putilov - Sokol (1917)';ch='加福德-普梯洛夫 - 索科尔（1917）'}
 foreach($lang in $labels.Keys){$ext=if($lang -eq 'default'){'pot'}else{'po'};$l=if($lang -eq 'default'){''}else{$labels[$lang]};$out="msgid `"`"`r`nmsgstr `"`"`r`n`"Content-Type: text/plain; charset=UTF-8\n`"`r`n`r`n";foreach($ctx in "desc/entity/$id","desc/squad/$id"){$out+="msgctxt `"$ctx`"`r`nmsgid `"$($labels.default)`"`r`nmsgstr `"$l`"`r`n`r`n"};W "localizations/$lang/interface/text/desc/desc_squad_ww1polish_garford_v16.$ext" $out}
 W 'validation.json' (([ordered]@{Asset=$id;Era=1917;CrewSlots=$seats;NativeCategoryTemplate=$sibling;Conquest=$conRow;Skirmish=$skRow;Research=$researchRow;IconSource='Exact original TBOE four-frame native icons';NoEntityChanges=$true;LiveTest=$false}|ConvertTo-Json -Depth 3))
}finally{$icons.Dispose();$set.Dispose();$veh.Dispose()}
