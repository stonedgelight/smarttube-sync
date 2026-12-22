# Diagnóstico: encontra os aparelhos com ADB na rede e o SmartTube em cada um.
$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$log = Join-Path $aqui 'diag_log.txt'
Start-Transcript -Path $log -Force | Out-Null
Write-Host "=== $(Get-Date -Format s)"
$adb = (Get-Command adb -ErrorAction SilentlyContinue).Source
Write-Host "adb: $adb"
if (-not $adb) { Write-Host 'SEM ADB NO PATH'; Stop-Transcript; exit 1 }
& adb version
Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | ForEach-Object {
  Write-Host "IF $($_.InterfaceAlias) IP $($_.IPv4Address.IPAddress) GW $($_.IPv4DefaultGateway.NextHop)"
}
$cfg = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1
$pref = ($cfg.IPv4Address.IPAddress -split '\.')[0..2] -join '.'
Write-Host "A procurar porta 5555 em $pref.1-254"
$tasks = @{}
1..254 | ForEach-Object {
  $ip = "$pref.$_"; $c = New-Object Net.Sockets.TcpClient
  $tasks[$ip] = @($c, $c.ConnectAsync($ip, 5555))
}
Start-Sleep -Milliseconds 2500
$abertos = @()
foreach ($k in $tasks.Keys) { if ($tasks[$k][1].Status -eq 'RanToCompletion' -and $tasks[$k][0].Connected) { $abertos += $k }; $tasks[$k][0].Close() }
Write-Host "Portas 5555 abertas: $($abertos -join ', ')"
foreach ($ip in $abertos) { & adb connect "${ip}:5555" }
Start-Sleep 3
& adb devices -l
$serials = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split '\t')[0] }
foreach ($s in $serials) {
  Write-Host "----- $s"
  & adb -s $s shell 'getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.release; pm list packages | grep -i -E "smarttube|liskov"; dumpsys window | grep -m1 -E "mCurrentFocus"; date +%s.%N'
}
Stop-Transcript | Out-Null
