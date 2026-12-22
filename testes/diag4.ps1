$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
Start-Transcript -Path (Join-Path $aqui 'diag4_log.txt') -Force | Out-Null
$serials = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split '\t')[0] }
foreach ($s in $serials) {
  Write-Host "----- $s"
  & adb -s $s push (Join-Path $aqui 'info.sh') /data/local/tmp/info.sh | Out-Null
  & adb -s $s shell sh /data/local/tmp/info.sh
}
Stop-Transcript | Out-Null
