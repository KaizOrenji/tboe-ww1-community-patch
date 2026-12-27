param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem
$src=Join-Path $Mod 'localizations\default\interface\text'; $target=Join-Path $Output 'localizations\default\interface\text\desc'; [IO.Directory]::CreateDirectory($target)|Out-Null
$enc=[Text.UTF8Encoding]::new($false,$true)
$keys=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach($p in Get-ChildItem $src -Recurse -Filter '*.pot' -File){foreach($k in [regex]::Matches([IO.File]::ReadAllText($p.FullName,$enc),'(?m)^msgctxt "([^"\r\n]+)"')){[void]$keys.Add($k.Groups[1].Value)}}
# Replace five empty templates that accidentally redeclare the French officer. French original remains intact.
foreach($f in 'eng','ita','rus','srb','tur'){$p=Join-Path $src "desc\desc_squad_tboe_$f.pot";$s=[IO.File]::ReadAllText($p,$enc);$ctx=[regex]::Matches($s,'(?m)^msgctxt "([^"\r\n]+)"');if($ctx.Count -ne 1 -or $ctx[0].Groups[1].Value -ne 'desc/squad/squad_officer_1_con_14_fra(fra)'){throw "Unexpected template $f"};$header=$s.Substring(0,$ctx[0].Index).Replace('France Squads',"$f Squads");[IO.File]::WriteAllText((Join-Path $target "desc_squad_tboe_$f.pot"),$header,$enc)}
# Preserve names of historical units, replace only mechanical ID tokens with display-friendly equivalents.
$words=@{can='Canadian';eng='British';anzac='ANZAC';an='ANZAC';ind='Indian';ita='Italian';rus='Russian';srb='Serbian';tur='Ottoman';usa='US';aus='Austro-Hungarian';bel='Belgian';bul='Bulgarian';fra='French';ger='German';inf='Infantry';reg='Regiment';mg='MG';medic='Medic';nco='NCO';hq='HQ';rifle='Rifle';gren='Grenade';how='Howitzer';h='Horse-drawn';convoy='Convoy';con='';ligh='Light';rsv='Reserve';autorifle='Automatic Rifle';scf='';berliet='Berliet';fiat15='Fiat 15'}
function Get-DisplayName([string]$id,[int]$period){
  $name=$id -replace '^squad_',''; $name=$name -replace '^(191[4-8])_',''; $name=$name -replace '_con_(14|15|16|17|18)(?=_|$)',''; $name=$name -replace '_(con)(?=_|$)','';
  $variant=''; if($name -match '_(\d+)$'){$variant=' (variant '+$Matches[1]+')';$name=$name -replace '_\d+$',''}
  $pieces=@(); foreach($t in ($name -split '_')){if(-not $t){continue};if($words.ContainsKey($t)){if($words[$t]){$pieces+=$words[$t]}}else{$pieces+=$t.Substring(0,1).ToUpperInvariant()+$t.Substring(1)}}
  $label=($pieces -join ' ')+$variant; if($period -ge 1914 -and $period -le 1918){$label+=" ($period)"};return $label
}
$z=[IO.Compression.ZipFile]::OpenRead((Join-Path $Mod 'resource\set.pak'));$added=@();try{
 foreach($f in 'aus','bel','bul','eng','fra','ger','ita','rus','srb','tur','usa'){
  $p="set/multiplayer/units/conquest/units_${f}_ww1.set";$s=[IO.StreamReader]::new($z.GetEntry($p).Open());$raw=$s.ReadToEnd();$s.Dispose();
  foreach($line in ($raw -split '\r?\n')){if($line -notmatch '^\s*\("[^"\r\n]+"' -or $line -notmatch 'name\(([^)]+)\)'){continue};$id=$Matches[1];if($line -notmatch 'side\((\w+)\)'){continue};$side=$Matches[1];if($line -notmatch 'period\((191[4-8])\)'){continue};$period=[int]$Matches[1];$key="desc/squad/$id($side)";
   if($keys.Add($key)){$label=Get-DisplayName $id $period;$added+=[pscustomobject]@{key=$key;label=$label;faction=$side}}
  }
 }
}finally{$z.Dispose()}
$header=@"
msgid ""
msgstr ""
"Project-Id-Version: TBOE Polish Patch\n"
"Language: en\n"
"MIME-Version: 1.0\n"
"Content-Type: text/plain; charset=UTF-8\n"
"Content-Transfer-Encoding: 8bit\n"

"@
$sb=[Text.StringBuilder]::new($header);foreach($v in ($added | Sort-Object key)){[void]$sb.AppendLine();[void]$sb.AppendLine(('msgctxt "'+$v.key+'"'));[void]$sb.AppendLine(('msgid "'+($v.label.Replace('"','\"'))+'"'));[void]$sb.AppendLine('msgstr ""')};[IO.File]::WriteAllText((Join-Path $target 'desc_squad_ww1polish_missing.pot'),$sb.ToString(),$enc)
$added|Group-Object faction|Select Name,Count|Format-Table -AutoSize; "Added $($added.Count) new display names."
