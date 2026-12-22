# Pede um link do YouTube (video ou playlist) e toca-o em sincronia nos aparelhos do aparelhos.json e no Chromecast.
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$Host.UI.RawUI.WindowTitle = 'Tocar em sincronia'
Write-Host 'Cola o link do YouTube (video ou playlist) e carrega Enter.' -ForegroundColor Cyan
Write-Host 'Para deixar aparelhos de fora, escreve os nomes (os do aparelhos.json) separados por virgulas quando perguntar. Enter para usar todos.' -ForegroundColor DarkGray
$url = Read-Host 'Link'
$sem = @((Read-Host 'Aparelhos a deixar de fora (ex.: tv)') -split '[,\s]+' | Where-Object { $_ })
$args2 = @{ Url = $url; Buffer = 8 }; if ($sem) { $args2.Sem = $sem }
& (Join-Path $aqui 'sync.ps1') @args2
Write-Host 'Pronto. Podes fechar esta janela.' -ForegroundColor Green
Read-Host 'Enter para fechar'
