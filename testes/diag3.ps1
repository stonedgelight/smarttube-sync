$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
Start-Transcript -Path (Join-Path $aqui 'diag3_log.txt') -Force | Out-Null
$serials = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split '\t')[0] }
$t = @'
v=$(getprop ro.build.version.release); s=$(getprop ro.build.version.sdk); m=$(getprop ro.product.model); echo "versao=$v sdk=$s modelo=$m"
echo "--- cmd media_session:"; cmd media_session 2>&1 | head -12
a=$(date +%s%N); cmd media_session list-sessions >/dev/null 2>&1; b=$(date +%s%N); echo "t_cmd_ms=$(( (b-a)/1000000 ))"
a=$(date +%s%N); input keyevent 0 >/dev/null 2>&1; b=$(date +%s%N); echo "t_input_ms=$(( (b-a)/1000000 ))"
a=$(date +%s%N); input keyevent 0 >/dev/null 2>&1; b=$(date +%s%N); echo "t_input2_ms=$(( (b-a)/1000000 ))"
echo "--- grupo input:"; id; ls -l /dev/input/ 2>&1 | head -5
echo "--- settings ntp:"; settings get global auto_time; settings get global ntp_server
'@ -replace "`r", ''
foreach ($s in $serials) {
  Write-Host "----- $s"
  & adb -s $s shell $t
}
Stop-Transcript | Out-Null
