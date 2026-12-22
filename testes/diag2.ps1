$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
Start-Transcript -Path (Join-Path $aqui 'diag2_log.txt') -Force | Out-Null
$serials = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split '\t')[0] }
foreach ($s in $serials) {
  Write-Host "----- $s"
  & adb -s $s shell getprop ro.product.model
  & adb -s $s shell getprop ro.build.version.release
  & adb -s $s shell getprop ro.build.version.sdk
  Write-Host 'pacotes:'
  (& adb -s $s shell pm list packages) | Where-Object { $_ -match 'smarttube|liskov|termux' }
  Write-Host 'foco:'
  (& adb -s $s shell dumpsys window windows) | Where-Object { $_ -match 'mCurrentFocus' } | Select-Object -First 1
  Write-Host 'ecra/bloqueio:'
  (& adb -s $s shell dumpsys power) | Where-Object { $_ -match 'mWakefulness=|mHoldingDisplaySuspendBlocker' }
  (& adb -s $s shell dumpsys window) | Where-Object { $_ -match 'mDreamingLockscreen|isStatusBarKeyguard|mShowingLockscreen' } | Select-Object -First 3
  Write-Host 'relogio (5 medidas: t_pc_antes t_aparelho t_pc_depois):'
  1..5 | ForEach-Object {
    $a = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $d = (& adb -s $s shell date +%s%N)
    $b = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    Write-Host "$a $d $b"
  }
  Write-Host 'audio:'
  (& adb -s $s shell dumpsys media.audio_flinger) | Where-Object { $_ -match 'Latency|latency' } | Select-Object -First 6
  (& adb -s $s shell dumpsys media_session) | Where-Object { $_ -match 'package=|state=PlaybackState' } | Select-Object -First 8
}
Stop-Transcript | Out-Null
