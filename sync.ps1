# Toca o mesmo video/playlist do YouTube no SmartTube (telemovel, TV, projetor) e no Chromecast, alinhados.
# Uso: sync.ps1 -Url "https://www.youtube.com/watch?v=...&list=..." [-Buffer 6] [-SemChromecast] [-Sem nome1,nome2]
#
# CONFIGURACAO: nada do equipamento esta escrito neste script. Fica em tres ficheiros ao lado dele (ver README):
#   aparelhos.json   aparelhos Android: modelo ADB, nome, pacote do SmartTube, metodo de play e de pausa (copiar de aparelhos.exemplo.json)
#   chromecast.json  endereco, identificador e nome do Chromecast, lido pelo cc.py (copiar de chromecast.exemplo.json)
#   calibracao.txt   um valor em ms por aparelho (copiar de calibracao.exemplo.txt)
param([string]$Url, [int]$Buffer = 6, [switch]$SemChromecast, [string[]]$Sem = @())
$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Url) { Write-Host 'Falta o link. Uso: sync.ps1 -Url "https://www.youtube.com/watch?v=...&list=..." [-Buffer 6] [-SemChromecast] [-Sem nome1,nome2]'; exit 1 }
$py = 'python'; $cc = Join-Path $aqui 'cc.py'
$sw = [Diagnostics.Stopwatch]::StartNew(); $base = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
function NowMs { [int64]($base + $sw.Elapsed.TotalMilliseconds) }
function Sh($s, $c) { (& adb -s $s shell $c 2>&1 | ForEach-Object { "$_" }) -join "`n" }
function Log($t) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss.fff'), $t) }
function Offset($s) {
  $p = New-Object Diagnostics.Process
  $p.StartInfo.FileName = 'adb'; $p.StartInfo.Arguments = "-s $s shell sh /data/local/tmp/relogio.sh"
  $p.StartInfo.UseShellExecute = $false; $p.StartInfo.RedirectStandardOutput = $true; $p.StartInfo.CreateNoWindow = $true
  [void]$p.Start(); $best = [double]::MaxValue
  while (-not $p.StandardOutput.EndOfStream) {
    $l = $p.StandardOutput.ReadLine(); $chegada = $base + $sw.Elapsed.TotalMilliseconds
    if ($l -match '^\d{15,}') { $dif = $chegada - ([double]$l.Trim() / 1000000.0); if ($dif -lt $best) { $best = $dif } }
  }
  $p.WaitForExit(); if ($best -gt 1e12) { return $null }; return [int64](-$best)
}
function Tecla($d, $f) { Sh $d.s "cat /data/local/tmp/$f > $($d.dev)" | Out-Null }
function Pausa($d) {
  switch ($d.pausa) { 'cmd' { Sh $d.s 'cmd media_session dispatch pause' | Out-Null } 'raw' { Tecla $d $d.teclaPausa } 'input' { Sh $d.s 'input keyevent 127' | Out-Null } }
}

# 0) configuracao dos aparelhos (aparelhos.json). Por aparelho:
#   modelo      modelo que o 'adb devices -l' mostra (model:...)
#   nome        nome usado nas mensagens, no -Sem e no calibracao.txt
#   pacote      pacote do SmartTube nesse aparelho
#   play, pausa metodo: 'cmd' (cmd media_session dispatch), 'raw' (tecla pre-gravada escrita no dispositivo de entrada) ou 'input' (input keyevent)
#   entrada     nome do dispositivo de entrada no 'getevent -pl' (so para 'raw'; conta o primeiro com esse nome)
#   teclaPlay, teclaPausa   ficheiros de tecla para 'raw'
$cfgFile = Join-Path $aqui 'aparelhos.json'
if (-not (Test-Path $cfgFile)) { Write-Host 'Falta o aparelhos.json. Copia o aparelhos.exemplo.json para aparelhos.json e ajusta-o aos teus aparelhos.'; exit 1 }
$cfg = @{}
foreach ($a in (Get-Content $cfgFile -Raw -Encoding UTF8 | ConvertFrom-Json).aparelhos) {
  $cfg[$a.modelo] = @{ nome=$a.nome; pkg=$a.pacote; play=$a.play; pausa=$a.pausa; entrada=$a.entrada; teclaPlay=$a.teclaPlay; teclaPausa=$a.teclaPausa; cal=0 }
}

# 1) religar aparelhos de rede e identificar por modelo
$cfgIP = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1
$pref = ($cfgIP.IPv4Address.IPAddress -split '\.')[0..2] -join '.'
$tasks = @{}; 1..254 | ForEach-Object { $ip = "$pref.$_"; $c = New-Object Net.Sockets.TcpClient; $tasks[$ip] = @($c, $c.ConnectAsync($ip, 5555)) }
Start-Sleep -Milliseconds 2000
foreach ($k in $tasks.Keys) { if ($tasks[$k][1].Status -eq 'RanToCompletion' -and $tasks[$k][0].Connected) { & adb connect "${k}:5555" 2>&1 | Out-Null }; $tasks[$k][0].Close() }
$cal = @{}; $calFile = Join-Path $aqui 'calibracao.txt'
if (Test-Path $calFile) { Get-Content $calFile | ForEach-Object { if ($_ -match '^(\S+)=(-?\d+)') { $cal[$Matches[1]] = [int]$Matches[2] } } }
$devs = @()
foreach ($l in (& adb devices -l)) {
  if ($l -match '^(\S+)\s+device .*model:(\S+)') { $s=$Matches[1]; $m=$Matches[2]
    if ($cfg.ContainsKey($m)) { $ja = $devs | Where-Object { $_.modelo -eq $m }
      if ($ja) { if ($s -notmatch ':') { $ja.s = $s } } else { $d = $cfg[$m].Clone(); $d.s = $s; $d.modelo = $m; if ($cal.ContainsKey($d.nome)) { $d.cal = $cal[$d.nome] }; $devs += $d } } }
}
$devs = @($devs | Where-Object { ($Sem -notcontains $_.nome) -and (((& adb -s $_.s get-state 2>&1) -join '') -match '^device') })
Log ("Aparelhos: " + (($devs | ForEach-Object { "$($_.nome)=$($_.s) cal=$($_.cal)" }) -join ', '))

# 2) preparar scripts e teclas
foreach ($d in $devs) {
  foreach ($f in (@('fire.sh','estado.sh','relogio.sh') + @($d.teclaPlay, $d.teclaPausa | Where-Object { $_ }))) { & adb -s $d.s push (Join-Path $aqui $f) "/data/local/tmp/$f" 2>&1 | Out-Null }
  if ($d.entrada) {
    $cur = $null; foreach ($line in ((Sh $d.s 'getevent -pl') -split "`n")) { if ($line -match 'add device \d+: (\S+)') { $cur = $Matches[1] }; if ($line -match ('name:\s+"' + [regex]::Escape($d.entrada) + '"') -and -not $d.dev) { $d.dev = $cur } }
    if (-not $d.dev) { Log "$($d.nome): dispositivo de entrada '$($d.entrada)' nao encontrado no getevent -pl" }
  }
  Sh $d.s 'input keyevent 224' | Out-Null
  Pausa $d
}

# 3) link normalizado, comeca no segundo 1 (o SmartTube aceita &t=; sem isto retoma do historico)
if ($Url -match '/shorts/([\w-]{11})') { $Url = "https://www.youtube.com/watch?v=$($Matches[1])" }
if ($Url -match 'youtu\.be/([\w-]{11})') { $Url = "https://www.youtube.com/watch?v=$($Matches[1])" + $(if ($Url -match '[?&]list=([\w-]+)') { "&list=$($Matches[1])" }) }
$vid = if ($Url -match '[?&]v=([\w-]{11})') { $Matches[1] } else { $null }
$lista = if ($Url -match '[?&]list=([\w-]+)') { $Matches[1] } else { $null }
$Url = "https://www.youtube.com/watch?v=$vid" + $(if ($lista) { "&list=$lista" }) + '&t=1'
Log "Link: $Url"

# 4) Chromecast em paralelo (carrega, pausa, volta ao segundo 1)
$ccJob = $null
if (-not $SemChromecast -and $vid) {
  $ccJob = Start-Job -ScriptBlock { param($py,$cc,$v,$l) & $py $cc load $v $l 2>&1 } -ArgumentList $py, $cc, $vid, $lista
}
Start-Sleep -Milliseconds 800
foreach ($d in $devs) { $r = Sh $d.s "am start -a android.intent.action.VIEW -d '$Url' -p $($d.pkg)"; Log "$($d.nome): $($r -replace "`n",' | ')" }

# 5) pausar cada aparelho logo que comeca a tocar
$t0 = NowMs; foreach ($d in $devs) { $d.pausado = $false }
do {
  foreach ($d in $devs) {
    if ($d.pausado) { continue }
    $e = Sh $d.s "sh /data/local/tmp/estado.sh $($d.pkg)"
    if ($e -match 'state=3\s+position=(\d+)') { Pausa $d; $d.pausado = $true; Log "$($d.nome): comecou a tocar ao fim de $([int](((NowMs) - $t0)/1000)) s, pausado" }
  }
  Start-Sleep -Milliseconds 300
} while (($devs | Where-Object { -not $_.pausado }) -and ((NowMs) - $t0) -lt 150000)
foreach ($d in ($devs | Where-Object { -not $_.pausado })) {
  $e = (Sh $d.s "sh /data/local/tmp/estado.sh $($d.pkg)") -replace "`n", ' | '
  Log "$($d.nome): nao comecou a tocar em 150 s, fica de fora. Estado: $e"
  Sh $d.s 'screencap -p /data/local/tmp/ecra.png' | Out-Null
  $null = New-Item -ItemType Directory -Force -Path (Join-Path $aqui 'tmp')
  & adb -s $d.s pull /data/local/tmp/ecra.png (Join-Path $aqui "tmp\falhou_$($d.nome).png") 2>&1 | Out-Null
}
$devs = @($devs | Where-Object { $_.pausado })
$ccInfo = $null
if ($ccJob) { $null = Wait-Job $ccJob -Timeout 90; $r = (Receive-Job $ccJob) -join ''; Log "chromecast: $r"; try { $ccInfo = ($r -replace '^[^{]*','') | ConvertFrom-Json } catch { $ccInfo = $null } }
Log "A deixar encher o buffer $Buffer s"; Start-Sleep -Seconds $Buffer

# 6) posicoes em pausa e relogios
foreach ($d in $devs) {
  $e = Sh $d.s "sh /data/local/tmp/estado.sh $($d.pkg)"
  $d.pos = 0; if ($e -match 'state=(\d+)\s+position=(-?\d+)') { $d.st = [int]$Matches[1]; $d.pos = [int64]$Matches[2] }
  $d.off = Offset $d.s
  Log "$($d.nome): pausa em $($d.pos) ms (estado $($d.st)), relogio = PC + $($d.off) ms"
}
$posTodos = @($devs | ForEach-Object { $_.pos })
if ($ccInfo -and $ccInfo.estado -eq 'PAUSED') { $posTodos += $ccInfo.pos_pausa_ms; Log "chromecast: pausa em $($ccInfo.pos_pausa_ms) ms" }
$pmin = ($posTodos | Measure-Object -Minimum).Minimum

# 7) agendar o play: quem esta mais adiantado arranca mais tarde
$T = (NowMs) + 5000
foreach ($d in $devs) {
  Sh $d.s 'rm -f /data/local/tmp/fire.out' | Out-Null
  $d.alvoPC = $T + ($d.pos - $pmin) - $d.cal
  $alvo = ([int64]$d.alvoPC + $d.off) % 1000000000
  $a2 = switch ($d.play) { 'cmd' { "$alvo cmd" } 'input' { "$alvo inp" } default { "$alvo raw $($d.dev) $($d.teclaPlay)" } }
  Sh $d.s "nohup sh /data/local/tmp/fire.sh $a2 >/dev/null 2>&1 &" | Out-Null
  Log "$($d.nome): play agendado para T+$($d.alvoPC - $T) ms"
}
$ccPlay = $null
if ($ccInfo -and $ccInfo.estado -eq 'PAUSED') {
  $ccCal = if ($cal.ContainsKey('chromecast')) { $cal['chromecast'] } else { 0 }
  $ccAlvo = $T + ($ccInfo.pos_pausa_ms - $pmin)
  $ccPlay = Start-Job -ScriptBlock { param($py,$cc,$a,$k) & $py $cc playat $a $k 2>&1 } -ArgumentList $py, $cc, $ccAlvo, $ccCal
  Log "chromecast: play agendado para T+$($ccAlvo - $T) ms (cal $ccCal)"
}
$maxAlvo = (@($devs | ForEach-Object { $_.alvoPC }) + @($(if ($ccPlay) { $ccAlvo } else { $T })) | Measure-Object -Maximum).Maximum
$espera = [int]($maxAlvo - (NowMs) + 3000); if ($espera -gt 0) { Start-Sleep -Milliseconds $espera }

# 8) verificar
foreach ($d in $devs) {
  $f = Sh $d.s 'cat /data/local/tmp/fire.out'
  if ($f -match 'alvo=(\d+) real=(\d+)') { Log "$($d.nome): disparou $([int64]$Matches[2] - [int64]$Matches[1]) ms depois do alvo" } else { Log "$($d.nome): fire.out -> $f" }
}
if ($ccPlay) { $null = Wait-Job $ccPlay -Timeout 20; Log "chromecast play: $((Receive-Job $ccPlay) -join '')" }
$res = @()
1..3 | ForEach-Object {
  $linha = @(); $vals = @{}
  foreach ($d in $devs) {
    $e = Sh $d.s "sh /data/local/tmp/estado.sh $($d.pkg)"
    $st = -1; $p = 0; $u = 0; $up = 0; $ns = 0
    if ($e -match 'state=(\d+)\s+position=(-?\d+).*updated=(\d+)') { $st=[int]$Matches[1]; $p=[int64]$Matches[2]; $u=[int64]$Matches[3] }
    if ($e -match 'uptime=([\d.]+) ns=(\d+)') { $up = [int64]([double]$Matches[1] * 1000); $ns = [int64]$Matches[2] }
    $posAgora = $p + $(if ($st -eq 3) { $up - $u } else { 0 })
    $tPC = [int64]($ns / 1000000) - $d.off
    $vals[$d.nome] = $posAgora - ($tPC - $T); $linha += "$($d.nome) est=$st"
  }
  if ($ccPlay) {
    $r = (& $py $cc status 2>&1) -join ''
    try { $j = ($r -replace '^[^{]*','') | ConvertFrom-Json; $vals['chromecast'] = $j.atraso_mediano_ms + $T; $linha += "chromecast est=$($j.estado)" } catch { $linha += "chromecast erro" }
  }
  $ref = ($vals.Values | Measure-Object -Maximum).Maximum
  Log ("Medida $_ -> " + ($linha -join ' ; ') + " || atras do mais adiantado: " + (($vals.Keys | Sort-Object | ForEach-Object { "$_ $($ref - $vals[$_]) ms" }) -join ', '))
  $res += ,$vals
  Start-Sleep -Seconds 3
}
