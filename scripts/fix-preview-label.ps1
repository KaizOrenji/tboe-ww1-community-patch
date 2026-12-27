param([Parameter(Mandatory)][string]$GameRoot,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$localeRoot=Join-Path $GameRoot 'localizations'
$key='main_menu2/multiplayer/menu_doctrine_modal_title'
$msg='Doctrine Unit Preview: '
$labels=[ordered]@{
 fr='Aperçu des unités de doctrine : '
 de='Vorschau der Doktrineinheiten: '
 es='Vista previa de unidades de doctrina: '
 it='Anteprima unità dottrina: '
 pl='Podgląd jednostek doktryny: '
 ru='Просмотр подразделений доктрины: '
 ua='Перегляд підрозділів доктрини: '
 tr='Doktrin birimlerine ön bakış: '
 ch='学说单位预览：'
}
function Has-Translation([string]$loc){
 $pak=Join-Path $localeRoot ($loc+'.pak')
 if(!(Test-Path -LiteralPath $pak)){return $false}
 $zip=[IO.Compression.ZipFile]::OpenRead($pak)
 try{foreach($e in $zip.Entries|Where-Object {$_.FullName -match '\.po$'}){
   $s=$e.Open();$r=[IO.StreamReader]::new($s,[Text.Encoding]::UTF8);try{$v=$r.ReadToEnd()}finally{$r.Dispose();$s.Dispose()}
   if($v -match ('(?m)^msgctxt "'+[regex]::Escape($key)+'"\r?\nmsgid "[^\r\n]*"\r?\nmsgstr "[^"]+"')){return $true}
 }}finally{$zip.Dispose()}
 return $false
}
$added=0
foreach($loc in $labels.Keys){
 if(Has-Translation $loc){continue}
 $relative="localizations/$loc/interface/text/dlg_ww1_preview_title.po";$dst=Join-Path $Output $relative
 $content=@('msgid ""','msgstr ""',('"Language: '+$loc+'\n"'),'"Content-Type: text/plain; charset=UTF-8\n"','',('msgctxt "'+$key+'"'),('msgid "'+$msg+'"'),('msgstr "'+$labels[$loc]+'"'),'') -join [Environment]::NewLine
 [IO.Directory]::CreateDirectory((Split-Path -Parent $dst))|Out-Null
 [IO.File]::WriteAllText($dst,$content,[Text.UTF8Encoding]::new($false))
 $added++
}
Write-Output "Doctrine preview title: $added locale overlays generated."
