# smarttube-sync

> Põe o mesmo vídeo ou playlist do YouTube a tocar alinhado em vários ecrãs Android (telemóvel, TV, projetor) e num Chromecast, a partir de um PC, só com ADB.

**English summary:** A PowerShell orchestrator that starts the same YouTube video in SmartTube on several Android devices and on a Chromecast, then aligns them. It pauses each device as soon as playback starts, measures every device's clock offset against the PC, and schedules a play command that runs on the device itself at a computed instant, using a pre-built raw input event to avoid process start-up latency. Device details live in local config files, and it has only been tested on the author's hardware. Not affiliated with SmartTube or YouTube.

## Porquê

Vários ecrãs na mesma casa: uma TV, um projetor, um Chromecast e um telemóvel. Pôr o mesmo vídeo em todos à mão não resulta: cada aparelho arranca com segundos de diferença, e alguns demoram dezenas de segundos a carregar.

Enviar "play" do PC para todos ao mesmo tempo também não resolve. Cada comando `adb shell` demora cerca de 100 ms a ir e a voltar, cada aparelho gasta um tempo diferente a lançar o processo que injeta a tecla, e os relógios dos aparelhos não estão certos entre si (num teste, o do telemóvel estava cerca de 0,7 s atrás do PC e o da TV cerca de 1,4 s).

## O que faz

- Procura na sub-rede do PC os aparelhos com ADB por rede (porta 5555), liga-se a eles e identifica-os pelo modelo que o `adb devices -l` devolve. Só trabalha com os modelos que estão em `aparelhos.json`.
- Normaliza o link do YouTube (vídeo, `youtu.be`, shorts, com ou sem playlist) e abre-o no SmartTube de cada aparelho, a começar no segundo 1.
- Carrega o mesmo vídeo no Chromecast, em paralelo, e deixa-o em pausa.
- Pausa cada aparelho assim que este começa a tocar. Quem não começar em 150 s fica de fora, com uma captura de ecrã guardada em `tmp/` para diagnóstico.
- Espera que os buffers encham, lê a posição em pausa de cada um e mede o desvio do relógio de cada aparelho em relação ao PC.
- Agenda o "play" para um instante comum, corrigido pela posição de cada aparelho e por uma calibração por aparelho. O disparo é feito por um script que fica a correr no próprio aparelho.
- No fim, lê quanto cada disparo se atrasou em relação ao alvo e faz três medições da posição relativa de todos.

## Como funciona

```mermaid
sequenceDiagram
  participant PC as PC (sync.ps1)
  participant A as Aparelho Android
  participant CC as Chromecast (cc.py)
  PC->>A: adb push de scripts e teclas
  PC->>A: am start VIEW (link com t=1)
  PC->>CC: load (vídeo, playlist)
  loop a cada 300 ms
    PC->>A: estado.sh (dumpsys media_session)
  end
  A-->>PC: state=3 (a tocar)
  PC->>A: pausa
  Note over PC,A: espera pelo buffer
  PC->>A: relogio.sh (40 leituras do relógio)
  A-->>PC: desvio = mínimo de (chegada - hora do aparelho)
  PC->>A: fire.sh alvo (fica a correr no aparelho)
  PC->>CC: playat alvo
  Note over A: dorme até ao alvo e escreve a tecla
  PC->>A: fire.out e posições (3 medições)
```

**Saber quando começou a tocar.** O `estado.sh` filtra o `dumpsys media_session` pelo pacote do SmartTube e devolve o `PlaybackState` mais recente: `state=3` é a tocar, `2` em pausa, `6` a carregar. Devolve também o tempo de atividade e o relógio do aparelho, para o PC poder calcular a posição "agora".

**Pausar primeiro, alinhar depois.** Os aparelhos demoram tempos muito diferentes a arrancar um vídeo (num teste, o projetor só começou a tocar entre os 25 e os 40 s). Por isso cada um é posto em pausa logo que começa, e o alinhamento só é feito com todos parados e com buffer.

**Desvio do relógio.** O `relogio.sh` imprime 40 vezes a hora do aparelho em nanossegundos, de 50 em 50 ms. O PC regista a hora de chegada de cada linha e fica com a menor diferença, ou seja, a leitura que menos tempo demorou a chegar. O que sobra de erro é a latência mínima do ADB, que é absorvida pela calibração.

**Instante do disparo.** Com `T` igual a "agora mais 5 s", o alvo de cada aparelho é:

```
alvo = T + (posição em pausa - menor posição de todos) - calibração
```

Quem ficou em pausa mais à frente arranca mais tarde, e todos ficam no mesmo ponto do vídeo. O alvo é convertido para o relógio do aparelho com o desvio medido.

**Disparo no próprio aparelho.** O `fire.sh` recebe o alvo e corre em segundo plano com `nohup`. A shell do Android faz contas a 32 bits, por isso o tempo é tratado em milissegundos módulo 10^9. Dorme em duas fases (até 300 ms antes do alvo, depois o resto) e dispara por um de três métodos, escolhido por aparelho no `aparelhos.json`. Na configuração de exemplo, que é a dos aparelhos do autor:

| Aparelho | Play | Pausa |
|---|---|---|
| Telemóvel | `cmd`: `cmd media_session dispatch play` | `cmd`: `cmd media_session dispatch pause` |
| TV | `raw`: escrita direta de `KEY_PLAY` (207) no dispositivo de entrada `virtual-search` | `raw`: escrita direta de `KEY_PAUSECD` (201) |
| Projetor | `raw`: escrita direta de `KEY_PLAYPAUSE` (164) no recetor de infravermelhos `ff200000.pwm` | `input`: `input keyevent 127` |

**Teclas pré-gravadas.** Os ficheiros `key164_32.bin`, `key201_32.bin` e `key207_32.bin` têm 64 bytes: quatro estruturas `input_event` no formato de 32 bits (tecla premida, sincronização, tecla largada, sincronização), com o tempo a zero. Dispará-los é um `cat ficheiro > /dev/input/eventN`, um único processo e uma única escrita. As alternativas medidas eram mais lentas e menos regulares: no telemóvel, `input keyevent` levou 94 a 99 ms e `cmd media_session` 67 ms só a executar; no projetor, a mesma tecla com quatro chamadas a `sendevent` levou 314 ms. Para outra tecla, `python ferramentas/gerar_tecla.py <código>` gera um ficheiro com o mesmo formato (reproduz os três ficheiros do repositório byte a byte).

**Chromecast.** O `cc.py` usa `pychromecast` com ligação direta por endereço (sem descoberta mDNS). O endereço, o identificador e o nome vêm do `chromecast.json`. `load` abre o vídeo pela app YouTube do Chromecast, espera que toque, pausa e recua para o segundo 1 se já tiver avançado. `playat` espera em ciclo apertado até ao instante pedido e envia o play. `status` devolve a mediana de sete amostras da posição.

**Calibração.** O `calibracao.txt` tem um valor em milissegundos por aparelho, subtraído ao alvo. Compensa o atraso próprio de cada aparelho entre receber a ordem e reproduzir. Os valores foram afinados em várias rondas no mesmo dia. No equipamento do autor ficaram em 390 ms (telemóvel), 55 ms (TV), -20 ms (projetor) e 20 ms (Chromecast).

## Hardware e requisitos

Aparelhos em que foi feito, identificados pelo que o `adb` e o `getprop` devolvem:

| Papel | Modelo ADB | Sistema | SmartTube |
|---|---|---|---|
| Telemóvel | `2201116SG` (Redmi Note 11 Pro 5G) | Android 13 | `org.smarttube.beta` |
| TV | `MiTV_MSSP3` (Xiaomi) | Android 9 | `org.smarttube.stable` |
| Projetor | `Projector` (`rk3326_rgo`, Rockchip RK3326) | Android 11 | `org.smarttube.stable` |
| Chromecast | modelo e geração não registados | | app YouTube |

No PC:

- Windows com Windows PowerShell 5.1;
- `adb` no PATH (usado: platform-tools 37.0.0);
- Python 3 com `pychromecast`, só para o Chromecast.

Nos aparelhos: ADB por rede na porta 5555 (ou cabo USB) e SmartTube instalado. Para o método `raw`, uma shell de ADB que consiga escrever em `/dev/input/event*` (aconteceu na TV sem root; no projetor o ADB tem root).

## Instalação

1. Pôr `adb` e `python` no PATH.
2. `pip install pychromecast` (dispensável com `-SemChromecast`).
3. Ligar o ADB por rede em cada aparelho e aceitar a autorização de depuração do PC. Ler antes a secção "Segurança e privacidade".
4. Copiar `aparelhos.exemplo.json` para `aparelhos.json` e ajustar aos aparelhos.
5. Copiar `chromecast.exemplo.json` para `chromecast.json` e pôr os dados do Chromecast (dispensável com `-SemChromecast`).
6. Copiar `calibracao.exemplo.txt` para `calibracao.txt`, com zeros, e afinar depois.

## Configuração

Nada do equipamento está escrito no `sync.ps1` nem no `cc.py`. Fica em três ficheiros locais, ao lado deles, que o `.gitignore` deixa fora do git.

`aparelhos.json` tem uma entrada por aparelho Android:

| Campo | Significado |
|---|---|
| `modelo` | modelo que o `adb devices -l` mostra (`model:...`) |
| `nome` | nome usado nas mensagens, no `-Sem` e no `calibracao.txt` |
| `pacote` | pacote do SmartTube nesse aparelho (`org.smarttube.stable` ou `org.smarttube.beta`) |
| `play`, `pausa` | método: `cmd`, `raw` ou `input` |
| `entrada` | nome do dispositivo de entrada no `getevent -pl`, para o método `raw`. Conta o primeiro com esse nome |
| `teclaPlay`, `teclaPausa` | ficheiros de tecla para o método `raw` |

Os métodos:

- `cmd`: `cmd media_session dispatch play` e `pause`.
- `raw`: escreve o ficheiro de tecla no dispositivo de entrada.
- `input`: `input keyevent 126` (play) e `127` (pausa). O play por `input` existe no `fire.sh`, mas não foi usado nos aparelhos do autor.

Para saber o que pôr: `adb devices -l` dá o modelo, e `testes/info.sh` lista os dispositivos de entrada e as teclas multimédia que cada um aceita. Os scripts `testes/teclas_tv.sh` e `testes/teclas_proj.sh` mostram como se testou que método funciona em cada aparelho.

`chromecast.json` tem o endereço IP (`host`), o identificador (`uuid`, lido em `http://IP:8008/setup/eureka_info`) e o nome (`nome`) do Chromecast. Os valores do exemplo são fictícios.

`calibracao.txt` tem uma linha `nome=valor` por aparelho, em milissegundos. Os nomes são os do `aparelhos.json`, mais `chromecast`. Sem ficheiro, ou sem linha para um aparelho, o valor é 0.

## Utilização

Com perguntas no ecrã (pede o link e os nomes dos aparelhos a deixar de fora):

```
"Tocar em sincronia.bat"
```

Direto:

```
powershell -ExecutionPolicy Bypass -File sync.ps1 -Url "https://www.youtube.com/watch?v=ID&list=LISTA"
powershell -ExecutionPolicy Bypass -File sync.ps1 -Url "https://youtu.be/ID" -Buffer 8 -Sem tv
powershell -ExecutionPolicy Bypass -File sync.ps1 -Url "https://youtu.be/ID" -SemChromecast
```

- `-Url`: link do vídeo ou da playlist. Obrigatório.
- `-Buffer`: segundos de espera depois de todos estarem em pausa (6 por omissão; o lançador usa 8).
- `-Sem`: nomes dos aparelhos a deixar de fora, os do `aparelhos.json` (no exemplo: `telemovel`, `tv`, `projetor`).
- `-SemChromecast`: não usa o Chromecast.

A saída mostra, por aparelho, quanto tempo levou a começar, a posição em pausa, o desvio do relógio, o atraso do disparo e, em três medições, quantos milissegundos cada um vai atrás do mais adiantado.

## Estrutura do repositório

```
sync.ps1                    orquestrador
Tocar em sincronia.ps1      pede o link e chama o sync.ps1
Tocar em sincronia.bat      abre o anterior com duplo clique
cc.py                       controlo do Chromecast (load, playat, status, pause)
fire.sh                     disparo agendado, corre no aparelho
relogio.sh                  40 leituras do relógio do aparelho
estado.sh                   estado e posição da sessão de media de um pacote
key164_32.bin               KEY_PLAYPAUSE, formato input_event de 32 bits
key201_32.bin               KEY_PAUSECD
key207_32.bin               KEY_PLAY
aparelhos.exemplo.json      exemplo de aparelhos.json (os aparelhos do autor)
chromecast.exemplo.json     exemplo de chromecast.json (valores fictícios)
calibracao.exemplo.txt      exemplo de calibracao.txt, um valor em ms por aparelho
README.md
LICENSE
.gitignore
.gitattributes
ferramentas/
  gerar_tecla.py            gera um ficheiro de tecla de 32 bits a partir do código da tecla
  ui.sh                     toques, teclas e captura da interface por ADB
  ui_ler.py                 lista os nós de um ui.xml do uiautomator
testes/
  diag.ps1                  procura os aparelhos na rede e o SmartTube em cada um
  diag2.ps1                 versões, estado do ecrã, relógio, áudio e sessões de media
  diag3.ps1                 tempo de execução de cmd media_session e de input keyevent
  diag4.ps1                 envia e corre o info.sh em cada aparelho
  diag.bat diag2.bat diag3.bat diag4.bat   abrem os anteriores com duplo clique
  info.sh                   teclas multimédia por dispositivo de entrada
  teclas_tv.sh              que método de play e pausa funciona na TV
  teclas_proj.sh            o mesmo no projetor
  raw_teste.sh              escreve um ficheiro de tecla num dispositivo de entrada e mede o tempo
  teste.sh                  testa o agendador do fire.sh com um alvo a 1,5 s
  teste_t.sh                testa o parâmetro t= do link (100, 0 e 1)
  proj_teste.sh             arranque de um vídeo no projetor, com o estado aos 3, 6, 10, 15, 25 e 40 s
  rede.sh                   rede do aparelho e erros recentes do SmartTube no logcat
  volume.sh                 lê ou define o volume de música
  key164_64.bin             variantes de teste de 112 bytes, não usadas pelo orquestrador
  key201_64.bin
  key207_64.bin
```

## Objetivos e decisões

**Objetivo.** O mesmo vídeo em todos os ecrãs da casa sem eco audível, lançado com um duplo clique.

**Porque o disparo corre no aparelho.** Um comando enviado do PC chega com a latência do ADB e do Wi-Fi, que varia. Um script que já está no aparelho e dorme até à hora certa só depende do relógio local. Num teste do agendador, o disparo aconteceu 20 ms depois do alvo no telemóvel e 33 ms na TV.

**Porque teclas em bruto.** Em cada aparelho testaram-se as vias disponíveis antes de escolher:

- TV: `input keyevent`, `media dispatch` e a escrita direta de `KEY_PLAY` / `KEY_PAUSECD` num dos dispositivos de entrada (`virtual-search`) funcionam. Noutros dispositivos de entrada da TV o resultado foi nulo ou irregular.
- Projetor: `KEY_PLAYPAUSE` no recetor de infravermelhos funciona como alternância. `cmd media_session dispatch` falha com uma exceção ("packageName may not be empty").
- Telemóvel: `cmd media_session dispatch` funciona sem tocar em dispositivos de entrada.

**O `&t=1` no link.** Sem ele o SmartTube retoma o vídeo onde o histórico o deixou, e cada aparelho começaria num ponto diferente.

**Sessão de media como fonte de verdade.** A posição e o estado vêm de `dumpsys media_session`, sem capturas de ecrã nem leitura da interface. Quando há mais de uma sessão do mesmo pacote, conta a mais recente.

**A TV de fora.** No dia em que isto foi feito a TV demorava demasiado a arrancar vídeos. O lançador pergunta que aparelhos ficam de fora, e o orquestrador exclui sozinho quem não tocar em 150 s.

## Estado e limitações

- Protótipo funcional, feito e afinado num único dia (18/12/2026), nos quatro aparelhos do autor.
- A precisão final entre aparelhos não ficou registada: os registos da última corrida não foram guardados. Ficaram guardados os tempos medidos nos testes, citados acima, e os valores de calibração.
- A leitura da configuração a partir de `aparelhos.json` e `chromecast.json` foi acrescentada ao preparar o repositório. A sintaxe e a leitura dos exemplos foram verificadas, mas esta versão ainda não foi corrida nos aparelhos.
- Só foi testado no equipamento do autor. Os exemplos de configuração descrevem esses aparelhos, e os números de dispositivo nos scripts de `testes/` (`event0`, `event2`, `event4`) são os deles.
- A calibração compensa latências de áudio e de descodificação que mudam com o vídeo, a rede e a carga do aparelho. Não há correção contínua: depois do arranque, cada aparelho segue ao seu ritmo.
- Numa playlist só o primeiro vídeo é alinhado.
- Só Windows: usa `Get-NetIPConfiguration` e Windows PowerShell 5.1.
- A varredura assume uma sub-rede /24 e usa a primeira interface com gateway.
- Depende do comportamento do SmartTube e de `dumpsys media_session`, que podem mudar entre versões.
- Os ficheiros `testes/key*_64.bin` têm 28 bytes por evento, e uma `input_event` de 64 bits tem 24. Ficam como registo do teste.

## Segurança e privacidade

- O script liga-se por ADB aos aparelhos configurados em `aparelhos.json` e controla-os: copia scripts e ficheiros de tecla para `/data/local/tmp`, injeta eventos de teclas, abre o SmartTube e, quando um aparelho não arranca, tira uma captura de ecrã.
- Para os encontrar, varre os 254 endereços da sub-rede do PC e faz `adb connect` a todos os que tiverem a porta 5555 aberta, mesmo que não estejam configurados. Nesses não executa mais nada. Usar só numa rede própria.
- ADB por rede aberto é um risco. Com a porta 5555 ligada, qualquer equipamento na mesma rede pode tentar ligar-se ao aparelho. Há aparelhos que aceitam a ligação sem pedir autorização, e no projetor do autor a shell de ADB tem root. Numa rede partilhada (trabalho, residência, Wi-Fi de convidados) o ADB por rede deve ficar desligado.
- Os `testes/diag*.ps1` correm em todos os aparelhos que o `adb devices` mostrar, configurados ou não. Gravam transcrições (`*_log.txt`) com o nome do PC, o utilizador e os endereços encontrados. O `.gitignore` deixa-as fora do git.
- Não guarda credenciais. Usa a conta que já estiver configurada no SmartTube e no Chromecast.
- `aparelhos.json`, `chromecast.json` e `calibracao.txt` são locais e ficam fora do git.
- Ficaram fora do repositório: registos, capturas de ecrã, uma cópia de segurança dos dados do SmartTube e os valores originais de volume.

## Como foi feito

Desenvolvido pelo autor numa sessão de trabalho com o Claude, com cada hipótese testada nos aparelhos reais antes de entrar no orquestrador.

## Licença

MIT. Dependências de terceiros mantêm as suas licenças. SmartTube e YouTube são marcas e projetos de terceiros, sem ligação a este repositório.

---
André Carmo · andrecarmo.pt
