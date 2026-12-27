param([Parameter(Mandatory=$true)][string]$ModRoot,[Parameter(Mandatory=$true)][string]$PackageRoot,[Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference='Stop';Add-Type -AssemblyName System.IO.Compression.FileSystem;Add-Type -AssemblyName System.Drawing
$utf8=New-Object System.Text.UTF8Encoding($false)
function Write-Text($rel,$s){$f=Join-Path $OutputRoot $rel; [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null;[IO.File]::WriteAllText($f,$s,$utf8)}
function Write-Bytes($rel,$b){$f=Join-Path $OutputRoot $rel;[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))|Out-Null;[IO.File]::WriteAllBytes($f,$b)}
function ReadZip($zip,$rel){$e=$zip.GetEntry($rel);if(!$e){throw "Missing $rel"};$r=[IO.StreamReader]::new($e.Open(),$utf8);try{$r.ReadToEnd()}finally{$r.Dispose()}}
function ReadEffective($rel){$p=Join-Path $PackageRoot ('resource/'+$rel);if(Test-Path $p){[IO.File]::ReadAllText($p,$utf8)}else{ReadZip $set $rel}}
$set=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/set.pak'));$vehicles=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/entity/-WW1/Vehicles.pak'));$icons=[IO.Compression.ZipFile]::OpenRead((Join-Path $ModRoot 'resource/interface.pak'))
# Five vetted exact source assets, native existing period drivers.
$specs=@(
 [pscustomobject]@{Faction='aus';Asset='austro-fiat';Slug='austro_fiat';Year=1914;Crew='aus_volunteer_moto';Supply=$false;Icon='austro-fiat';Model='Austro-Fiat';Price=150;RP=1;Depends=''},
 [pscustomobject]@{Faction='aus';Asset='austro-fiat_s';Slug='austro_fiat_s';Year=1914;Crew='aus_volunteer_moto';Supply=$true;Icon='austro-fiat_s';Model='Austro-Fiat';Price=200;RP=1;Depends='austro_fiat'},
 [pscustomobject]@{Faction='bel';Asset='berliet_s_bel';Slug='berliet_s_bel';Year=1915;Crew='bel_crew_1';Supply=$true;Icon='berliet_s';Model='Berliet';Price=200;RP=1;Depends=''},
 [pscustomobject]@{Faction='rus';Asset='austin2-3_transport';Slug='austin2_3_transport';Year=1915;Crew='rus_motor_crew';Supply=$false;Icon='austin2-3_transport';Model='Austin 2–3';Price=150;RP=1;Depends=''},
 [pscustomobject]@{Faction='rus';Asset='ostin2-3';Slug='ostin2_3';Year=1915;Crew='rus_motor_crew';Supply=$true;Icon='austin2-3_transport';Model='Austin 2–3';Price=200;RP=1;Depends='austin2_3_transport'}
)
function Name($s){'squad_ww1polish_'+$s.Slug+'_con('+$s.Faction+')'}
$labels=[ordered]@{
 default=@('Transport truck','Supply truck');fr=@('Camion de transport','Camion de ravitaillement');de=@('Transport-Lkw','Versorgungs-Lkw');es=@('Camión de transporte','Camión de suministros');it=@('Autocarro da trasporto','Autocarro rifornimenti');pl=@('Ciężarówka transportowa','Ciężarówka zaopatrzeniowa');ru=@('Транспортный грузовик','Грузовик снабжения');ua=@('Транспортна вантажівка','Вантажівка постачання');tr=@('Nakliye kamyonu','İkmal kamyonu');ch=@('运输卡车','补给卡车')
}
$rows=@();$generated=@();
try{
 foreach($s in $specs){
  $id=Name $s;$defs=@($vehicles.Entries|Where-Object Name -EQ ($s.Asset+'.def'));if($defs.Count -ne 1){throw "Entity absent/ambiguous $($s.Asset)"};$def=ReadZip $vehicles $defs[0].FullName
  if($def -notmatch 'properties/car\.ext' -or ($def -match 'properties/resupply\.inc') -ne $s.Supply){throw "Wrong vehicle category $id"}
  $breed="set/breed/mp/$($s.Faction)/$($s.Year)/$($s.Crew).set";if(-not $set.GetEntry($breed)){throw "Missing exact crew asset $breed"}
  $inf=ReadEffective "set/multiplayer/units/conquest/inf_$($s.Faction)_ww1.set";if($inf -notmatch ('\{"mp/'+$s.Faction+'/'+$s.Year+'/'+[regex]::Escape($s.Crew)+'"')){throw "Missing crew declaration $breed"}
  $rows+=[pscustomobject]@{ID=$id;Asset=$s.Asset;EntityDefinition=$defs[0].FullName;Faction=$s.Faction;Year=$s.Year;Crew=$breed;Icon=$s.Icon;Cost=$s.Price;Research=$s.RP;Role=if($s.Supply){'Supply'}else{'Transport'};SourceIconExact=($s.Icon -eq $s.Asset)}
 }
 foreach($g in ($specs|Group-Object Faction)){
  $f=$g.Name;$unitRel="set/multiplayer/units/conquest/units_${f}_ww1.set";$units=ReadEffective $unitRel;$treeRel="set/dynamic_campaign/unit_research_${f}.set";$tree=ReadEffective $treeRel;
  $newUnitText="`n; WW1 Polish V10 - source-backed non-combat logistics vehicles`n";$newResearch="; --- V10 Logistics vehicles ---`n";$maxYear=($g.Group.Year|Measure-Object -Maximum).Maximum;
  $positionMatches=[regex]::Matches($tree,'\bposition\s+(-?\d+)\s+(-?\d+)');$maxY=($positionMatches|ForEach-Object{[int]$_.Groups[2].Value}|Measure-Object -Maximum).Maximum
  $header=[regex]::Match($tree,'(?m)^; --- 08 Support ---\s*');if(!$header.Success){throw "Missing support category anchor $f"};
  $before=$tree.Substring(0,$header.Index);$after=$tree.Substring($header.Index);$cutY=([regex]::Matches($after,'\bposition\s+(-?\d+)\s+(-?\d+)')|%{[int]$_.Groups[2].Value}|Measure-Object -Minimum).Minimum
  if($cutY -le 3){throw "Invalid insertion row $f"};$after=[regex]::Replace($after,'\bposition\s+(-?\d+)\s+(-?\d+)',{param($m)'position '+$m.Groups[1].Value+' '+([int]$m.Groups[2].Value+2)})
  $x=if($maxYear -eq 1914){0}else{4};$y=$cutY;$newIDs=@();
  foreach($s in $g.Group){$id=Name $s;if($units.Contains('"'+$id+'"') -or $tree.Contains('"'+$id+'"')){throw "Duplicate $id"};$newIDs+=$id
   $stage=if($s.Year -eq 1914){1}else{10};$requires=if($s.Depends){'squad_ww1polish_'+$s.Depends+'_con('+$f+')'}elseif($s.Year -eq 1915){'reinforcement_stage_3'}else{''};
   $newUnitText+='{"'+$id+'"'+"`n`t"+'("squad_vehicle" side('+$f+') period('+$s.Year+') min_stage('+$stage+') max_stage(99) cw(2) cp(2) vehicle('+$s.Asset+') crew('+$s.Crew+':1))'+"`n`t"+'{cost '+$s.Price+'}'+"`n}`n`n"
   $newResearch+='{"'+$id+'" requires "'+$requires+'" costs '+$s.RP+' position '+$x+' '+$y+'}'+"`n";$x++
  }
  $u=$units.TrimEnd()+"`n"+$newUnitText;$t=$before+$newResearch+"`n"+$after
  $nodes=@([regex]::Matches($t,'(?m)^\{(?:\s*tech\s+)?"([^"\r\n]+)"\s+requires\s+"([^"\r\n]*)"\s+costs\s+\d+\s+position\s+(\d+)\s+(\d+)\}'))
  if($nodes.Count -ne $positionMatches.Count+$g.Count){throw "Unexpected tree node count $f $($nodes.Count)"};$ids=@{};$coords=@{};foreach($n in $nodes){$id=$n.Groups[1].Value;$xy=$n.Groups[3].Value+','+$n.Groups[4].Value;if($ids.ContainsKey($id) -or $coords.ContainsKey($xy)){throw "Duplicate node / coord $f $id $xy"};$ids[$id]=$true;$coords[$xy]=$true}
  foreach($n in $nodes){foreach($p in ($n.Groups[2].Value.Split(' ',[StringSplitOptions]::RemoveEmptyEntries))){if(!$ids.ContainsKey($p)){throw "Missing prerequisite $f $p"}}}
  foreach($id in $newIDs){if(!$ids.ContainsKey($id) -or ([regex]::Matches($u,'\{"'+[regex]::Escape($id)+'"')).Count -ne 1){throw "Cross-link failure $id"}}
  Write-Text ('resource/'+$unitRel) $u;Write-Text ('resource/'+$treeRel) $t;$generated+=('resource/'+$unitRel),('resource/'+$treeRel)
 }
 # Generate UI portrait frames from the model's installed real icon, using existing 112x140 TGA layout.
 # ostin2-3 lacks exact icon; use same Austin chassis art, clearly named Supply in the localized card.
 foreach($s in $specs){$id=Name $s;$prefix='resource/interface/scene/portrait_squad/';$ebm="{bitmap`n";for($state=0;$state -lt 4;$state++){$source=('interface/scene/unit_icon/{0}_{1:00}.png' -f $s.Icon,$state);$e=$icons.GetEntry($source);if(!$e){throw "Missing card icon $source"};$in=$e.Open();$ms=[IO.MemoryStream]::new();$in.CopyTo($ms);$ms.Position=0;$img=[Drawing.Image]::FromStream($ms,$true,$true);$bmp=[Drawing.Bitmap]::new(112,140,[Drawing.Imaging.PixelFormat]::Format32bppArgb);$gr=[Drawing.Graphics]::FromImage($bmp);try{$gr.Clear([Drawing.Color]::FromArgb(255,24,24,22));$gr.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;$scale=[Math]::Min(112.0/$img.Width,140.0/$img.Height);$w=[int]($scale*$img.Width);$h=[int]($scale*$img.Height);$gr.DrawImage($img,([int]((112-$w)/2)),([int]((140-$h)/2)),$w,$h)}finally{$gr.Dispose();$img.Dispose();$ms.Dispose();$in.Dispose()};$b=[byte[]]::new(62764);$b[2]=2;$b[12]=112;$b[14]=140;$b[16]=32;$b[17]=8;$dl=$bmp.LockBits([Drawing.Rectangle]::new(0,0,112,140),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb);try{for($y=0;$y -lt 140;$y++){[Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($dl.Scan0,$y*$dl.Stride),$b,18+(139-$y)*448,448)}}finally{$bmp.UnlockBits($dl);$bmp.Dispose()};$footer=[Text.Encoding]::ASCII.GetBytes("TRUEVISION-XFILE."+[char]0);[Array]::Copy($footer,0,$b,$b.Length-$footer.Length,$footer.Length);$name=('{0}_{1:00}.tga' -f $id,$state);Write-Bytes ($prefix+$name) $b;$generated+=($prefix+$name);$ebm+=' {frame "'+$name+'"}'+"`n"};$ebm+="}`n";Write-Text ($prefix+$id+'.ebm') $ebm;$generated+=($prefix+$id+'.ebm')}
 # Native default + nine Steam-selected locale catalogs. Preserve all prior catalogs.
 foreach($lang in $labels.Keys){$sout='msgid ""'+"`n"+'msgstr ""'+"`n"+'"Content-Type: text/plain; charset=UTF-8\n"'+"`n`n";foreach($s in $specs){$i=if($s.Supply){1}else{0};$en=$s.Model+' — '+$labels.default[$i];$loc=$s.Model+' — '+$labels[$lang][$i];$id=Name $s;$sout+='msgctxt "desc/squad/'+$id+'"'+"`n"+'msgid "'+$en+'"'+"`n"+'msgstr "'+$(if($lang -eq 'default'){''}else{$loc})+'"'+"`n`n"};$ext=if($lang -eq 'default'){'pot'}else{'po'};$rel="localizations/$lang/interface/text/desc/desc_squad_ww1polish_vehicles_v10.$ext";Write-Text $rel $sout;$generated+=$rel}
 Write-Text 'validation.json' (([ordered]@{Units=$rows;Generated=$generated;Count=$rows.Count;Notes='Five exact installed non-combat vehicle assets. Existing trees preserve prior nodes, costs and dependencies; following rows shifted by two in changed factions. Existing original crew breeds + declarations verified. Four model-icon frames each. Austin supply uses existing same-chassis transport icon, Berliet supply uses existing model family icon. 10 native locales. No live test.'}|ConvertTo-Json -Depth 6))
}finally{$set.Dispose();$vehicles.Dispose();$icons.Dispose()}