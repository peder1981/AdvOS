# AdvOS — Documentação Técnica

> Sistema operacional com a interface inteira escrita em X-Polio, rodando sobre o AdvPP e o NixOS. Versão 0.1.1.

## 1. Visão geral

O AdvOS é o computador pessoal do autor do [AdvPP](https://github.com/peder1981/X-Polio) e serve
de vitrine do compilador. Ele mostra que X-Polio, a linguagem do ERP, consegue sustentar
um ambiente de trabalho completo: um painel de configurações, um instalador de sistema
operacional, um editor de código com terminal e um monitor do sistema.

| Item | Valor |
|------|-------|
| Versão | 0.1.1 |
| Aparelho-alvo | Lenovo 100e Gen 3 Chromebook (placa Google Vilboz, família zork, AMD 3015e "Dali") |
| Firmware exigido | UEFI Full ROM do MrChromebox |
| Base | NixOS 25.05, kernel LTS 6.12 |
| Compilador/VM | AdvPP `advplc` v4.8.5 |
| Interface | Componentes X-Polio servidos por `advplc serve` e exibidos em Chromium `--app` |
| Gerenciador de janelas | sway (Wayland), layout em abas |
| Login | greetd + tuigreet |
| Fontes X-Polio | 5 arquivos `.prw`, cerca de 1.500 linhas, codificação CP-1252 |
| ISO | `advos-0.1.1-x86_64.iso`, 2,37 GB |
| SHA-256 da ISO | `4d2f70d064e32426dddf55e503095551193a6ab09ad06e48fc7424b25f63fda8` |

![AdvOS live no QEMU: painel e instalador abertos](img/qemu-01-live.png)

### 1.1 Princípios do projeto

1. **Tudo o que o usuário vê é X-Polio.** Linux e NixOS só cuidam de hardware e serviços.
2. **Instalação offline e sem compilar nada.** O sistema de destino vai pronto dentro da ISO.
3. **Nenhum comando passa por shell.** Os argumentos vão separados para o programa.
4. **A tela nunca congela.** Toda operação lenta roda num processo filho.
5. **Reprodutível e testado de ponta a ponta.** Uma flake Nix gera tudo, e o QEMU instala e
   dá boot no resultado.

## 2. Arquitetura

### 2.1 Camadas

```
┌──────────────────────────────────────────────────────────────────────┐
│ Programas X-Polio (.prw, CP-1252)                                    │
│   painel.prw · instalador.prw · apps/ide.prw · apps/monitor.prw      │
│   comum.prw (incluído pelos outros)                                  │
├──────────────────────────────────────────────────────────────────────┤
│ AdvPP: advplc serve  (VM + servidor HTTP/SSE + frontend X-Polio)     │
│   PoApp, PoPage, PoMenu, PoWidget, PoInput, PoSelect, PoTable,       │
│   PoProgress, PoGauge, PoChart, AdvCodeEditor, AdvTerminal...        │
├──────────────────────────────────────────────────────────────────────┤
│ Sessão: greetd → advos-session → sway → advos-painel → Chromium --app│
├──────────────────────────────────────────────────────────────────────┤
│ NixOS 25.05: NetworkManager, BlueZ, PipeWire, systemd, logind        │
├──────────────────────────────────────────────────────────────────────┤
│ Linux 6.12: amdgpu, rtw88, btrtl, sdhci/mmc, snd ACP3x               │
└──────────────────────────────────────────────────────────────────────┘
```

### 2.2 Processos e portas

| Processo | Usuário | Porta | Quando |
|----------|---------|-------|--------|
| `advplc serve painel.prw` | usuário da sessão | 8686 | sempre |
| `advplc serve --apps share/advos/apps` | usuário da sessão | 8688 | sempre |
| `advplc serve instalador.prw` (serviço `advos-instalador`) | root | 8687 | só no live |
| `advplc run instalador.prw` (serviço `advos-autoinstall`) | root | — | só com `advos.autoinstall=` no kernel |

Os servidores escutam apenas em `localhost`. O `advos-painel` reinicia sozinho
o servidor que cair (`while :; do advplc serve ...; sleep 1; done`). Ele exporta
`ADVPP_WEBUI_HIDE_LOG=1`: a saída dos comandos de sistema (o `ConOut` de `Exec`) vai para o
log da sessão e não aparece no painel de log da janela.

### 2.3 Como uma tela X-Polio nasce de X-Polio

1. O Chromium abre `http://localhost:8686`. O `advplc serve` entrega o frontend X-Polio.
2. O frontend abre um fluxo SSE (`/events?s=<sessão>`). O servidor executa a `User Function Main`
   do programa.
3. O programa cria os componentes (`PoApp():New`, `PoPage():New`...) e chama `oApp:Activate()`.
4. `Activate` envia o evento `ui` com `op: mount` e a árvore de componentes. A partir daí, entra
   num laço de eventos que não bloqueia.
5. Cliques e digitação voltam por `POST /ui`. O servidor chama o code-block do componente
   (`OnChange`, `OnSelect`, ação de botão) e devolve, em lote, os patches da tela.
6. `oApp:Spawn(cmd, aArgs, bLinha, bFim)` inicia um processo filho. Cada linha de saída chama
   `bLinha`, e o fim do processo chama `bFim`, tudo dentro do mesmo laço de eventos. Por isso a
   tela continua respondendo.
7. `oApp:SetTimer(nMs, bBloco)` agenda tarefas periódicas, com mínimo de 100 ms.

### 2.4 Sequência de boot

**Live (pendrive):**

1. O kernel e o initrd do NixOS montam a ISO em `/iso`.
2. O systemd sobe o NetworkManager, o BlueZ, o PipeWire e o serviço `advos-instalador` (root, :8687).
3. O greetd faz o login automático do usuário `advos` (`initial_session`), que não tem senha.
4. O `advos-session` define o layout de teclado e as variáveis Wayland e executa o sway.
5. O `sway.conf` chama `advos-painel`, que sobe os servidores 8686 e 8688 e abre as janelas
   do painel e, por existir `/etc/advos/live`, do instalador.

**Sistema instalado:**

1. O systemd-boot (UEFI) inicia o NixOS a partir das partições `ADVOS-ESP` e `advos-root`.
2. No primeiro boot, o `advos-primeiro-boot` lê `/var/lib/advos/usuario.conf`, cria o usuário,
   define a senha, o fuso e o teclado e **apaga o arquivo**.
3. O greetd mostra o tuigreet com a saudação "Bem-vindo ao AdvOS".
4. Depois do login, a sessão é a mesma do live, sem o instalador.

![Login do sistema instalado (QEMU, boot UEFI)](img/qemu-02-login.png)

## 3. Instalador (`src/instalador.prw`)

### 3.1 Modos de execução

A `User Function Main` decide o modo pelas variáveis de ambiente:

| Variável | Modo | Uso |
|----------|------|-----|
| `ADVOS_DISCO` (+ `ADVOS_LOGIN`, `ADVOS_SENHA`, opcionais `ADVOS_NOME`, `ADVOS_TECLADO`, `ADVOS_FUSO`) | `InstAuto`: instala sem interação e grava `/run/advos-autoinstall.rc` | Teste em QEMU |
| `ADVOS_CONF=<arquivo>` | `InstConf`: lê `chave=valor`, instala e grava `<arquivo>.rc` | Processo filho chamado pela tela |
| nenhuma | `Assistente`: tela X-Polio | Uso normal no live |

### 3.2 Fluxo na tela

![Tela inicial do assistente](img/inst-01-inicio.png)

O assistente é uma página única com três widgets: **1. Onde instalar**, **2. Você** e
**3. Região**. Embaixo fica o botão **Instalar**.

- **Disco.** `ListaDiscos()` lê `lsblk -dnbpPo NAME,SIZE,TYPE,RO,TRAN,MODEL` e aceita só
  discos (`TYPE=disk`) graváveis (`RO=0`) com 16 GB ou mais. Ficam de fora `zram`, `loop`,
  as partições `boot` do eMMC e o disco de onde o live iniciou. Esse disco é descoberto com
  `findmnt -no SOURCE /iso` e `lsblk -npo PKNAME`. Cada disco recebe um rótulo legível, como
  "Armazenamento interno (eMMC)", "SSD NVMe" ou "Disco USB".
- **Nome e login.** Ao digitar o nome, `SugereLogin()` propõe o login: primeiro nome, em
  minúsculas, sem acento.
- **Senha.** Pelo menos 4 caracteres, digitada duas vezes.
- **Teclado e fuso.** ABNT2 ou US; 12 fusos (os brasileiros, Lisboa e UTC).

![Validação](img/inst-02-validacao.png)

`Confere()` valida tudo antes de pedir a confirmação. Um erro aparece na etiqueta de status
(vermelha) e numa notificação (`oApp:Notify`).

| Regra | Mensagem |
|-------|----------|
| Nenhum disco escolhido | "Escolha o disco onde instalar." |
| Login inválido (`LoginValido`) | "Nome de usuário inválido: use de 1 a 32 caracteres..." |
| Senha curta | "A senha precisa ter pelo menos 4 caracteres." |
| Senhas diferentes | "As duas senhas não são iguais." |

![Dados preenchidos](img/inst-03-preenchido.png)

![Confirmação final](img/inst-04-confirmacao.png)

A confirmação (`oApp:Confirm`) repete disco, nome, usuário, teclado e fuso e avisa: "TUDO o
que existe em /dev/... será APAGADO para sempre". **Nada é alterado no disco antes deste
clique.**

### 3.3 Instalação num processo filho

`Inicia()` faz o seguinte:

1. Cria `$RUNTIME_DIRECTORY/instalacao.conf` **já com permissão 0600** (`install -m 600 /dev/null`)
   e só depois grava os dados, inclusive a senha. O `RuntimeDirectory` do serviço é
   `/run/advos-instalador`, com modo 0700.
2. Desabilita o botão, mostra o widget "Instalando" e põe o status em amarelo.
3. Executa `env ADVOS_CONF=<arquivo> advplc run instalador.prw` com `oApp:Spawn`.
4. `Progresso()` recebe cada linha. Ela entra no registro, que guarda as últimas 200 linhas,
   e as linhas `[n/total] passo...` movem a barra e o texto dela.
5. `Terminou()` apaga o arquivo de dados e o `.rc` e mostra o resultado: sucesso, com a
   oferta de reiniciar, ou a falha, com o botão liberado para tentar de novo.

![Progresso](img/inst-05-progresso.png)

![Registro dos comandos](img/inst-06-copiando.png)

### 3.4 Os 13 passos de `Instalar()`

Antes de começar, `Instalar()` confere se `/etc/advos/sistema-alvo` aponta para um sistema
com `init`. Também revalida o login, a senha e o caminho do disco (`/dev/...`). Para disco
com nome terminado em número (`mmcblk0`, `nvme0n1`), as partições levam o sufixo `p`. Depois,
desmonta qualquer resto de uma tentativa anterior.

| # | Passo | Comando |
|---|-------|---------|
| 1 | Apagando assinaturas antigas | `wipefs -a <disco>` |
| 2 | Criando tabela de partições | `sgdisk --zap-all <disco>` |
| 3 | Criando partições | `sgdisk -n1:0:+512M -t1:ef00 -c1:ADVOS-ESP -n2:0:0 -t2:8300 -c2:advos-root` |
| 4 | Avisando o kernel | `partprobe <disco>` |
| 5 | Esperando os dispositivos | `udevadm settle --timeout=30` |
| 6 | Formatando a partição de boot | `mkfs.fat -F 32 -n ADVOS-ESP <p1>` |
| 7 | Formatando o sistema | `mkfs.ext4 -F -q -L advos-root <p2>` |
| 8 | Montando o sistema | `mount <p2> /mnt` |
| 9 | Criando /boot | `mkdir -p /mnt/boot` |
| 10 | Montando o boot | `mount -o umask=0077 <p1> /mnt/boot` |
| 11 | Copiando o AdvOS | `nixos-install --system <alvo> --root /mnt --no-root-passwd --no-channel-copy` |
| 12 | Preparando a configuração do usuário | `install -d -m 0700 /mnt/var/lib/advos` |
| 13 | Gravando usuário e finalizando | grava `usuario.conf` (0600), `sync`, `umount -R /mnt` |

Se um passo falha, a instalação desmonta `/mnt` e devolve "Falhou no passo: <nome>". O
registro na tela mostra a saída do comando que falhou.

![Instalação concluída](img/inst-07-concluido.png)

### 3.5 Por que a instalação é offline

O `nix/instalado.nix` é genérico. As partições são montadas por rótulo (`advos-root`,
`ADVOS-ESP`), e o usuário só é criado no primeiro boot. Por isso o sistema de destino pode ser
construído **antes**, na máquina que gera a ISO, e entrar nela por `isoImage.storeContents`.
O instalador só roda `nixos-install --system <caminho-pronto>`. Ele não avalia expressões Nix,
não compila e não baixa nada. Essa decisão resolveu um travamento de horas do `nixos-install`
em eMMC visto num projeto anterior.

## 4. Painel (`src/painel.prw`)

O painel é um `PoApp` com `PoMenu` lateral e sete páginas. Ele roda como o usuário da sessão.

![Início](img/painel-01-inicio.png)

### 4.1 Início

- **Quatro cartões de estado**, atualizados a cada 15 s por `SetTimer`:
  - rede ativa, por `nmcli -t -f NAME,TYPE connection show --active`;
  - bateria, pelo sysfs `/sys/class/power_supply/BAT*`;
  - memória em uso, por `/proc/meminfo` (`MemTotal - MemAvailable`);
  - data e hora.
- **Aplicativos:** Instalar o AdvOS (só no live), Navegador, Mini IDE X-Polio, Monitor do sistema,
  James, Jogos e Terminal. Os apps X-Polio abrem em outra janela com `swaymsg exec advos-abrir <url>`, sem
  bloquear o painel.
- **Ajustes rápidos:** botões `tertiary` com `SetCols(2)` que levam às páginas do painel. A
  função `Atalho()` existe para que cada bloco capture a sua página, e não a variável do laço.

### 4.2 Wi-Fi

![Wi-Fi](img/painel-02-wifi.png)

- `PoSwitch` liga e desliga o rádio (`nmcli radio wifi on|off`).
- **Procurar redes** roda `nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan yes`
  em `Spawn`. `SplitNm()` separa os campos e respeita os `\:` escapados pelo nmcli. Redes
  ocultas e repetidas são descartadas.
- Um clique numa rede conhecida ou aberta conecta direto. Numa rede protegida, aparece o widget
  de senha.

![Senha da rede](img/painel-03-wifi-senha.png)

- Se a conexão falha, o perfil salvo é apagado (`nmcli connection delete id`). Assim, a próxima
  tentativa pede a senha de novo.

### 4.3 Bluetooth

![Bluetooth](img/painel-04-bluetooth.png)

- **Nenhum `bluetoothctl` roda antes de a tela montar.** Sem adaptador, o comando pode esperar
  para sempre. Um timer de 300 ms, que roda uma vez só, liga o rádio e lista os pareados com
  `Spawn` e `--timeout`. O `tests/serve.sh` cobre esse caso com um `bluetoothctl` que nunca
  responde.
- **Procurar (10 s):** `bluetoothctl --timeout 10 scan on` e depois `devices`.
- **Conectar:** `pair` → `trust` → `connect`, encadeados nos blocos de fim de cada `Spawn`.
- **Desconectar** e **Esquecer** (`disconnect`, `remove`).

![Bluetooth conectado](img/painel-05-bluetooth-conectado.png)

### 4.4 Som, tela e teclado, energia

![Som](img/painel-06-som.png)

- **Som:** volume (0% a 100%) e mudo da saída e do microfone com `wpctl set-volume|set-mute
  @DEFAULT_AUDIO_SINK@|@DEFAULT_AUDIO_SOURCE@`, mais um teste com `speaker-test`.
- **Tela e teclado:** brilho com `brightnessctl set` (sem root, pela regra udev do grupo
  `video`). O layout é aplicado com `swaymsg input type:keyboard xkb_layout` e gravado em
  `~/.config/advos/teclado`, que o `advos-session` lê no próximo login.

![Tela e teclado](img/painel-07-tela.png)

- **Sobre:** fabricante e modelo (DMI), firmware, kernel, memória, disco, bateria e versão do
  `advplc`.
- **Energia:** suspender (`systemctl suspend`). Reiniciar e desligar pedem confirmação.

![Energia](img/painel-08-energia.png)

## 5. Aplicativos (`src/apps/`)

Os aplicativos são servidos por `advplc serve --apps <dir> --port 8688`. Cada `.prw` do diretório
vira a rota `/app/<nome>`, e cada janela é uma sessão independente.

### 5.1 Mini IDE X-Polio (`ide.prw`)

![Mini IDE](img/ide-01-editor.png)

- **Aba Editor:** `AdvCodeEditor` (CodeMirror 6 com realce X-Polio). O **Ctrl+S** grava o fonte
  num arquivo temporário e roda `advplc check <arq> --format json` em `Spawn`. O JSON traz `ok`,
  `line`, `col` e `message`. O erro vira um marcador na linha e coluna e aparece na etiqueta
  de status. Se a saída não for JSON (por exemplo, o `advplc` abortou), a etiqueta mostra
  a saída como aviso em vez de quebrar a tela.

![Erro marcado pelo advplc check](img/ide-02-erro.png)

- **Aba Terminal:** `AdvTerminal` (xterm.js com pty real) roda o `$SHELL` do usuário.

![Terminal](img/ide-03-terminal.png)

### 5.2 Monitor do sistema (`monitor.prw`)

![Monitor do sistema](img/monitor-01.png)

A cada 2 s, o monitor atualiza:

- `PoGauge`: memória em uso;
- `PoProgress`: carga da bateria;
- `PoChart` de linha: load average de 1 minuto, com até 60 pontos.

### 5.3 James (`james.prw`)

Chat com um modelo local servido por um `llama-server` com API
OpenAI-compatible. O app conversa multi-turno: guarda o histórico em memória
(system prompt + últimos 20 turnos), envia `POST /v1/chat/completions` via
`curl` em `PoApp:Spawn` (assíncrono, não trava a janela) e mostra a resposta
num `PoTable`.

**Voz (push-to-talk):** o botão "Falar" grava `mic_seg` segundos de áudio
16 kHz mono com `arecord -d` em `/tmp/james_in.wav` (duração fixa porque a
imagem não tem `pkill` para parar o processo; a contagem regressiva aparece
no status), envia ao `POST /v1/audio/transcriptions` (multipart) e injeta a
transcrição como se o usuário tivesse digitado. Com `voz=sim`, cada resposta
do James é sintetizada via `POST /tts` (`{"input","voice"}` → WAV 24 kHz) e
tocada com `aplay` em `/tmp/james_out.wav`; falhas de voz não quebram o
chat.

**Pré-requisitos:** nenhum na ISO padrão — o backend **asm** viaja
embutido no pacote (`share/james/`: `asm-llm-lfm3`, `asmllm_server.py` e os
três `.asmbin` de texto/áudio/codec, ~2,4 GB). A alternativa `llama` exige
instalação manual: um `llama-server` (llama.cpp b11960+) e o GGUF
`LiquidAI/LFM3-Omni-2B-GGUF` (Q4_K_M) em `/var/lib/james/`.

**Como iniciar:** o backend sobe sozinho no boot da sessão —
`advos-james` (chamado por `advos-painel`) semeia
`~/.config/advos/james.conf` no primeiro boot quando o payload asm está
completo (backend=asm + caminhos da ISO) e sobe o servidor via
`systemd-run --user --unit=james-llm`. Sem conf e sem payload utilizável,
tenta o backend `llama` se houver `llama-server` + GGUF; sem nada, sai em
silêncio. Ao abrir o app, o health check (`GET /health`) tenta subir o
servidor sozinho com `systemd-run` e retenta uma vez. Se falhar, o status
avisa e o servidor pode ser iniciado manualmente:

```sh
# backend asm (o da ISO)
python3 /nix/store/*-advos-*/share/james/asmllm_server.py \
  --bin /nix/store/*-advos-*/share/james/asm-llm-lfm3 \
  --text-model /nix/store/*-advos-*/share/james/models/text.asmbin \
  --audio-model /nix/store/*-advos-*/share/james/models/audio.asmbin \
  --codec-model /nix/store/*-advos-*/share/james/models/codec.asmbin \
  --port 8080 --threads 4
# ou backend llama
llama-server -m /var/lib/james/lfm3-omni-2b.gguf --port 8080 -c 8192
```

**Configuração** em `~/.config/advos/james.conf` (uma `chave=valor` por linha):

| Chave | Default | Significado |
|-------|---------|-------------|
| `modelo` | `/var/lib/james/lfm3-omni-2b.gguf` | caminho do GGUF |
| `porta` | `8080` | porta do llama-server |
| `url` | derivada de `porta` | endpoint do chat completions |
| `health` | derivada de `porta` | endpoint de health check |
| `voz` | `sim` | `nao` desliga a fala (TTS) das respostas |
| `voz_nome` | `male` | voz do TTS: `male` ou `female` |
| `mic_seg` | `6` | segundos de gravação do push-to-talk (1–60) |
| `asr` | derivada de `porta` | endpoint de transcrição (`/v1/audio/transcriptions`) |
| `tts` | derivada de `porta` | endpoint de síntese (`/tts`) |
| `backend` | `asm` na ISO (autodetect); `llama` sem payload | `llama` (llama-server) ou `asm` (shim `asmllm_server.py` sobre o `asm-llm-lfm3` do llm.asm — inferência 100% asm, sem llama.cpp) |
| `asm_text` | `<iso>/share/james/models/text.asmbin` | `.asmbin` do backbone texto (v3 Q8) — só `backend=asm` |
| `asm_audio` | `<iso>/share/james/models/audio.asmbin` | `.asmbin` v6 áudio (encoder+depth decoder) — só `backend=asm` |
| `asm_codec` | `<iso>/share/james/models/codec.asmbin` | `.asmbin` v1 codec (TTS → WAV) — só `backend=asm` |
| `asm_bin` | `<iso>/share/james/asm-llm-lfm3` | binário asm-llm-lfm3 — só `backend=asm` |
| `asm_shim` | `<iso>/share/james/asmllm_server.py` | shim HTTP Python (`tools/asmllm_server.py` do repo llm.asm) — só `backend=asm` |

**Backend asm (`backend=asm`):** o app sobe `python3 asmllm_server.py
--bin <asm_bin> --text-model <asm_text> --audio-model <asm_audio>
--codec-model <asm_codec> --port <porta> --threads 4` via
`systemd-run --user --unit=james-llm`. O shim expõe os mesmos endpoints
(`/health`, `/v1/chat/completions`, `/v1/audio/transcriptions`, `/tts`)
executando o binário asm one-shot por request — serializado por lock.
Requer `python3` no sistema (presente em `nix/base.nix`). Cada inferência
remapeia os `.asmbin` (~700 MB) — latência maior que o llama-server, mas
zero dependência de llama.cpp. Chat, ASR e TTS verificados E2E: o TTS
verbaliza o texto de entrada (roundtrip TTS->ASR conferido).

**Português e voz:** o system prompt define o James como mordomo digital que
responde sempre em português brasileiro, com fala formal e cortês. O TTS envia
`"lang":"pt"` e o ASR envia `language=pt`, e a voz padrão é `male` (a única voz
masculina do LFM3-Omni — `GET /props` lista apenas `female` e `male`; os
parâmetros `speed`/`loudness`/`pitch` não são suportados por este modelo e são
rejeitados com HTTP 400).

**Limitações da Fase 0:** a gravação é por duração fixa (sem hands-free nem
push-to-talk com soltar-a-tecla), e o TTS usa as vozes `female`/`male` do
próprio `llama-server`.

### 5.4 Jogos (`jogos.prw` e `jogo_*.prw`)

Menu "Jogos" com cinco clássicos escritos em X-Polio puro, renderizados via
`PoHtml` (`<pre>` monoespaçado) com boards ASCII/ANSI e input por
`PoPage:OnKeyDown` (teclas normalizadas, sem modificadores). O loop é um
`PoApp:SetTimer` — o mínimo aceito é **100 ms**, então jogos que precisam
de passo menor rodam dois sub-passos por tick (ex.: `jogo_gorila`).

| App | Rota | Descrição |
|-----|------|-----------|
| `jogos.prw` | `/app/jogos` | Menu com cards que abrem cada jogo numa janela (`advos-abrir`) |
| `jogo_tetris.prw` | `/app/jogo_tetris` | Tetris clássico |
| `jogo_bricks.prw` | `/app/jogo_bricks` | Breakout/Bricks |
| `jogo_gorila.prw` | `/app/jogo_gorila` | Gorila de QBasic: 2 jogadores, física de projétil com vento |
| `jogo_nibbles.prw` | `/app/jogo_nibbles` | Snake (Nibbles) |
| `jogo_poker.prw` | `/app/jogo_poker` | Video Poker "Jacks or Better", 1–5 cartas, sem apostas em fichas |

**Peculiaridades do advplc para jogos:** `aS` é token reservado (use `aJ`);
atribuição esparsa `a[i]:=v` não estende array (use `aAdd`); não há evento
de keyup — movimento contínuo usa janelas de tempo no keydown; o POST de
tecla para `/ui` usa o campo `"value"`. As strings dos jogos são ASCII-only
(os fontes são CP1252).

## 6. Rotinas comuns (`src/comum.prw`)

| Função | O que faz |
|--------|-----------|
| `Exec(cCmd, aArgs)` | Executa sem shell (`ProcRun`) e devolve `{nRc, aLinhas}` com stdout e stderr |
| `ExecVer(cCmd, aArgs)` | Igual, mas ecoa `$ comando` e cada linha no console (registro do instalador) |
| `Saida(cCmd, aArgs)` | Primeira linha da saída, ou `""` em erro |
| `Junta(aItens, cSep)` | Concatena com separador |
| `LeArq(cArq)` | Lê um arquivo e tira as quebras de linha |
| `Campo(cLinha, cChave)` | Valor de `CHAVE="valor"` numa linha do `lsblk -P` |
| `SplitNm(cLinha)` | Separa uma linha do `nmcli -t` nos `:` não escapados |
| `GiB(nBytes)` | Formata "31,3 GB" |
| `Bateria()` | "Bateria 87% (descarregando)", ou `""` sem bateria |
| `LoginValido(cLogin)` | `[a-z][a-z0-9_-]{0,31}`, fora da lista de nomes reservados |
| `SugereLogin(cNome)` | "João da Silva" vira `joao`; o padrão é `usuario` |
| `Limpa(cTexto)` | Remove CR e LF (o arquivo de configuração tem uma chave por linha) |

## 7. Sessão gráfica (`sessao/`)

| Arquivo | Papel |
|---------|-------|
| `advos-session` | Chamado pelo greetd. Lê o layout (`~/.config/advos/teclado`, depois `/var/lib/advos/teclado`, senão `br`), exporta as variáveis Wayland e executa o sway |
| `sway.conf` | Layout em abas, fundo `#1f4e79`, touchpad com toque e rolagem natural, atalhos e fileira superior do Chromebook |
| `advos-painel` | Sobe os servidores 8686 e 8688 em laço, espera responderem e abre as janelas. No live, abre também o instalador (8687) |
| `advos-abrir` | `chromium --app=<url>` com perfil próprio (`~/.config/advos-painel`) |

### 7.1 Atalhos

| Tecla | Ação |
|-------|------|
| Pesquisar + Espaço | reabre o painel |
| Pesquisar + Enter | terminal (foot) |
| Pesquisar + Q | fecha a janela |
| Alt+Tab, Pesquisar+Tab | próxima janela |
| F1 / F2 / F3 / F4 | voltar / recarregar / tela cheia / próxima janela |
| F6 / F7 | brilho − / + |
| F8 / F9 / F10 | mudo / volume − / volume + |
| Teclas `XF86*` | as mesmas funções, quando o firmware manda teclas multimídia |

O sistema instalado bloqueia a tela (`swaylock`) depois de 10 minutos parado e antes de
suspender.

## 8. Módulos Nix (`nix/`, `flake.nix`)

| Módulo | Conteúdo |
|--------|----------|
| `flake.nix` | Entrada `nixpkgs` 25.05. Saídas: `advos` (pacote), `alvo` (sistema instalado), `iso`, `teste-boot` (kernel, initrd e cmdline do live para o QEMU) |
| `pacote.nix` | Instala o `advplc` intacto em `libexec/` com um wrapper que o executa pelo `ld-linux` da glibc do Nix. Instala também os `.prw` em `share/advos` e os scripts de sessão com o PATH substituído |
| `hardware-vilboz.nix` | Firmware redistribuível, microcode AMD, módulos do initrd (eMMC, NVMe, USB), `amdgpu` cedo, Bluetooth, PipeWire com UCM próprio (oficial + `acp3xalc5682101` da comunidade), fstrim, zram, tampa suspende |
| `base.nix` | NetworkManager, locale pt_BR, console ABNT2, sway, pacotes (Chromium, foot, brightnessctl, wpctl, bluez...), fontes Noto, greetd + tuigreet. Cortes de peso: speechd (cerca de 650 MB) e registro de flakes (cerca de 180 MB) |
| `instalado.nix` | Partições por rótulo, systemd-boot sem variáveis EFI, `hostName = advos`, swayidle/swaylock e o serviço `advos-primeiro-boot` |
| `live.nix` | Perfil `installation-cd-minimal`, `storeContents = [ alvo ]`, squashfs zstd-15, usuário `advos` sem senha com login automático, serviços `advos-instalador` e `advos-autoinstall` |

## 9. Segurança

| Ponto | Tratamento |
|-------|------------|
| Execução de comandos | Sempre `ProcRun(cmd, aArgs)`, sem shell. Nomes de rede, de aparelho e de usuário não são interpretados |
| Exposição de rede | Todos os servidores em `localhost` |
| Senha do usuário no live | Arquivo criado vazio já em 0600, dentro de diretório 0700 em `/run` (tmpfs), e apagado no fim |
| Senha no disco de destino | `/var/lib/advos/usuario.conf` em 0600, dentro de diretório 0700; lido e **apagado** no primeiro boot |
| Disco do live | Nunca aparece na lista; só discos graváveis com 16 GB ou mais |
| Confirmação | Nada é escrito antes da confirmação explícita, que mostra o disco que será apagado |
| Login | Lista de nomes reservados (`root`, `advos`, `nixos`, `daemon`...) e formato restrito |
| Usuário do live | `advos` sem senha, só na mídia live (padrão de ISOs de instalação) |
| Limite conhecido | A senha de Wi-Fi vai como argumento do `nmcli` e fica visível no `ps` por cerca de 1 s. Para um notebook de um usuário só, isso foi aceito. A melhoria é gravar o perfil pelo D-Bus do NetworkManager (anotado no código) |

## 10. Testes

### 10.1 `make unidade`

1. `advplc check src/instalador.prw src/painel.prw`: checagem de sintaxe.
2. `advplc run tests/unidade.prw`: 20 asserções sobre `SplitNm`, `Campo`, `GiB`, `LoginValido`,
   `SugereLogin`, `Limpa`, `Junta`, `Exec` e `Saida`. Imprime `UNIDADE-OK`.
3. `tests/serve.sh`:
   - o instalador e o painel começam com uma tela (`"type":"ui"`), não com o programa terminando;
   - o painel monta (`"op":"mount"` em até 5 s) mesmo com um `bluetoothctl` que nunca responde;
   - os apps `ide` e `monitor` montam em `serve --apps`.
   Imprime `SERVE-OK`.

### 10.2 `make teste` (ponta a ponta em QEMU/KVM)

| Fase | O que acontece | Critério |
|------|----------------|----------|
| 1. Live gráfico | Boot da ISO; espera o greetd; 60 s para sway, Chromium e `advplc serve` | captura `fase1-live.ppm` |
| 2. Instalação automática | Boot com `advos.autoinstall=/dev/vda` num disco qcow2 de 24 GB; o `instalador.prw` instala com `teste`/`teste123` | `ADVOS-INSTALL-RC=OK` na serial |
| 3. Boot UEFI do disco | OVMF; primeiro boot cria o usuário | `ADVOS-PRIMEIRO-BOOT-OK` na serial e captura `fase3-login.ppm` |

Resultado com a ISO 0.1.1 publicada: **E2E-OK**. A instalação automática terminou em cerca de
330 s de VM.

### 10.3 Sobre as capturas desta documentação

- `qemu-01-live.png` e `qemu-02-login.png` são capturas reais da ISO 0.1.1 no QEMU: a do login vem da fase 3 do `make teste`; a do live, do mesmo boot da fase 1 com F4 para trazer o painel à frente.
- As demais foram feitas com `advplc serve` no computador de desenvolvimento, num namespace de
  usuário sem privilégios, com `/mnt` em tmpfs e com os comandos de sistema (`lsblk`,
  `sgdisk`, `mkfs.*`, `nixos-install`, `nmcli`, `bluetoothctl`, `wpctl`, `systemctl`...)
  trocados por scripts que imprimem `(simulado)`. Redes, aparelhos e discos são fictícios.
  Memória, carga e bateria são as do computador de captura.

## 11. Gerar, gravar e instalar

```sh
make nix-cliente   # uma vez
make advplc        # opcional: recompila vendor/advplc a partir de ../AdvPP
make iso           # resultado-iso/iso/advos-0.1.1-x86_64.iso
make unidade       # testes rápidos
make teste         # testes + ponta a ponta em QEMU
make pdf           # regenera este documento
```

Na release do GitHub, a ISO vem em duas partes (limite de 2 GB por arquivo):

```sh
cat advos-0.1.1-x86_64.iso.part-* > advos-0.1.1-x86_64.iso
sha256sum -c advos-0.1.1-x86_64.iso.sha256
sudo dd if=advos-0.1.1-x86_64.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

No Chromebook com o firmware MrChromebox UEFI, pressione `Esc` no boot, escolha o pendrive e
siga o assistente.

## 12. Armadilhas resolvidas

| Problema | Causa | Solução |
|----------|-------|---------|
| Segfault no `ld.so` ao rodar o `advplc` | `patchelf` corrompe binários Go (o advplc usa purego) | Wrapper que chama `ld-linux-x86-64.so.2 --library-path` com o binário intacto |
| Chromium sem nenhum texto no live | `installation-cd-minimal` desliga fontconfig, ícones e MIME | `mkForce true` em `fonts.fontconfig`, `xdg.icons` e `xdg.mime` |
| O daemon Nix 2.18 rejeita o `closureInfo` do initrd | Subcaminhos de pacote (`.../lib`) como raiz | Overlay de `closureInfo` que usa a raiz do pacote; cliente Nix 2.28 em `.nix-cliente` |
| O disco virtual do teste lota | `/run/user/1000` é tmpfs de 3,5 GB | Arquivos do E2E em `~/.cache/advos-e2e` |
| `kill $!` não para o QEMU | Função bash com `&` deixa `$!` apontando para o subshell | `exec` dentro da função `qemu()` |
| Painel parado em "executando" no QEMU | `bluetoothctl` síncrono antes do `Activate`, sem adaptador | Timer de 300 ms + `Spawn` com `--timeout` |
| Captura preta da janela no QEMU | Chromium sem GPU não repinta sem entrada | `virtio-tablet-pci` + `mouse_move` antes do `screendump` |

## 13. Estado e próximos passos

**Pronto e testado em VM:**

- ISO live com sessão gráfica;
- instalador X-Polio;
- instalação offline;
- boot UEFI;
- criação do usuário no primeiro boot;
- painel com 7 páginas;
- Mini IDE, Monitor, James e Jogos.

**A validar no aparelho real (Lenovo 100e Gen 3):**

- Wi-Fi e Bluetooth pelo painel;
- áudio (as UCM `acp3xalc5682m98` e `acp3xalc5682101`);
- teclas da fileira superior;
- gestos do touchpad.

Se o som não sair, rode `aplay -l` no terminal. O nome da placa indica qual configuração UCM
falta em `nix/hardware-vilboz.nix`.

## 14. Estrutura do repositório

```
AdvOS/
├── flake.nix, flake.lock, Makefile
├── src/
│   ├── comum.prw          rotinas comuns (incluído pelos outros)
│   ├── painel.prw         painel / área de trabalho
│   ├── instalador.prw     assistente de instalação
│   └── apps/
│       ├── ide.prw        Mini IDE X-Polio
│       ├── monitor.prw    Monitor do sistema
│       ├── james.prw      James (chat; backend llama-server ou asm)
│       ├── jogos.prw      menu dos jogos
│       └── jogo_*.prw     tetris, bricks, gorila, nibbles, poker
├── sessao/                advos-session, advos-painel, advos-abrir, advos-james, sway.conf
├── tools/preparar-james.sh  popula ../advos-james (payload asm do James,
│                          ~2,4 GB fora do repo — input flake path:)
├── nix/                   base, hardware-vilboz, instalado, live, pacote
├── tests/                 unidade.prw, serve.sh, e2e.sh
├── vendor/                advplc (AdvPP v4.12.1) + advplc.rev
└── docs/                  AdvOS.md, AdvOS.pdf, img/
```
