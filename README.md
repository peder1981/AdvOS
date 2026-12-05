# AdvOS

**Um sistema operacional cuja interface inteira é escrita em X-Polio.**

O AdvOS foi feito para o **Lenovo 100e Gen 3 Chromebook** (placa Google Vilboz, AMD 3015e).
Kernel Linux e NixOS cuidam dos drivers. O painel, as configurações, o instalador e os
aplicativos são programas X-Polio (`.prw`, em CP-1252, como no ERP de referência) que rodam no
[AdvPP](https://github.com/peder1981/X-Polio). As telas são desenhadas com componentes **X-Polio**
servidos pelo `advplc serve`.

![AdvOS live: painel X-Polio em X-Polio, com o instalador na aba ao lado (QEMU)](docs/img/qemu-01-live.png)

<sub>Captura real da ISO 0.1.1 inicializada no QEMU/KVM (mesmo boot da fase 1 do `make teste`, com F4 para trazer o painel à frente).
As abas no topo são janelas do sway: "Instalar o AdvOS" e "AdvOS".</sub>

📘 **Documentação completa (PDF):** [docs/AdvOS.pdf](docs/AdvOS.pdf)

---

## Destaques

- **Interface 100% X-Polio.** O painel, o instalador, a Mini IDE, o Monitor e o James somam
  cerca de 1.800 linhas de X-Polio. Não há uma linha de JavaScript escrita à mão no AdvOS.
- **Instalação offline em 5 passos.** O sistema de destino já vem pronto dentro da ISO.
  O instalador só particiona, formata e copia: não compila nada e não precisa de rede.
- **Nada é apagado antes da confirmação final.** O pendrive de onde o live iniciou nunca
  aparece na lista de discos.
- **Sem shell.** Todo comando do sistema roda com argumentos separados (`ProcRun`), sem
  passar por `sh -c`. Metacaracteres não são interpretados.
- **Operações lentas não travam a tela.** Varredura de Wi-Fi, pareamento Bluetooth e a
  própria instalação rodam em processos filhos (`PoApp:Spawn`).
- **Reprodutível.** Uma flake Nix gera a ISO. O teste em QEMU instala o sistema num disco
  virtual e dá boot UEFI nele.

## Arquitetura

```
greetd (login) ─► sway (janelas em abas) ─► Chromium --app ─► advplc serve painel.prw      :8686  (usuário)
                                                       ├─► advplc serve --apps src/apps   :8688  (Mini IDE, Monitor, James)
                                                       └─► advplc serve instalador.prw    :8687  (root, só no live)
```

Cada janela é um Chromium em modo aplicativo (`--app`), sem barra de endereço. O
`advplc serve` executa o programa X-Polio e mantém a tela X-Polio sincronizada por SSE
(servidor → tela) e `POST /ui` (tela → servidor). Todos os servidores escutam só em
`localhost`.

---

## Instalador

O assistente roda como root no sistema live. Ele aparece numa tela única: disco, usuário
e região.

| | |
|---|---|
| ![Tela inicial do instalador](docs/img/inst-01-inicio.png) | ![Validação: nenhum disco escolhido](docs/img/inst-02-validacao.png) |
| **1. Tela inicial.** Só aparecem discos graváveis com 16 GB ou mais. O pendrive do live fica de fora. | **2. Validação.** Cada erro aparece na etiqueta de status e numa notificação. |
| ![Dados preenchidos](docs/img/inst-03-preenchido.png) | ![Confirmação final](docs/img/inst-04-confirmacao.png) |
| **3. Preenchido.** O login é sugerido a partir do nome: "Maria da Conceição" vira `maria`, sem acento. | **4. Confirmação.** Mostra o resumo e avisa que o disco será apagado. Antes disso, nada é alterado. |
| ![Progresso](docs/img/inst-05-progresso.png) | ![Registro da instalação](docs/img/inst-06-copiando.png) |
| **5. Progresso.** A barra avança com as linhas `[n/13]` do processo filho. | **6. Registro.** Cada comando executado e a saída dele. |
| ![Instalação concluída](docs/img/inst-07-concluido.png) | ![Pronto](docs/img/inst-08-pronto.png) |
| **7. Concluído.** Oferece reiniciar. | **8. Pronto.** O status final, em verde. |

<sub>As telas 1 a 8 foram capturadas com `advplc serve src/instalador.prw` no computador de
desenvolvimento. Os comandos de disco (`lsblk`, `sgdisk`, `mkfs`, `nixos-install`...)
foram trocados por versões simuladas, que imprimem `(simulado)`. É a mesma técnica de
`tests/serve.sh`, e nenhum disco real foi tocado. A instalação de verdade é exercida pelo
`make teste` em QEMU (veja [Testes](#testes)).</sub>

## Painel

O painel usa `PoApp` + `PoMenu`. Ele roda como o usuário logado e reabre com
**Pesquisar + Espaço**.

![Início do painel](docs/img/painel-01-inicio.png)

| | |
|---|---|
| ![Wi-Fi](docs/img/painel-02-wifi.png) | ![Senha de rede protegida](docs/img/painel-03-wifi-senha.png) |
| **Wi-Fi.** Liga e desliga o rádio e lista as redes por sinal. A varredura roda em segundo plano. | **Rede protegida.** Pede a senha. Redes conhecidas ou abertas conectam direto. |
| ![Bluetooth](docs/img/painel-04-bluetooth.png) | ![Bluetooth conectado](docs/img/painel-05-bluetooth-conectado.png) |
| **Bluetooth.** Procura por 10 s e mostra os aparelhos pareados. | **Conectar.** Faz `pair` → `trust` → `connect` em cadeia, sem travar a tela. |
| ![Som](docs/img/painel-06-som.png) | ![Tela e teclado](docs/img/painel-07-tela.png) |
| **Som.** Volume e mudo da saída e do microfone (`wpctl`), mais um teste dos alto-falantes. | **Tela e teclado.** Brilho e layout (ABNT2/US). O layout vale na hora e nos próximos logins. |
| ![Energia](docs/img/painel-08-energia.png) | |
| **Energia.** Suspender, reiniciar e desligar. Reiniciar e desligar pedem confirmação. | |

<sub>As telas do painel e dos aplicativos também foram capturadas no computador de
desenvolvimento, com `nmcli`, `bluetoothctl`, `wpctl` e `swaymsg` simulados. Redes e
aparelhos são fictícios. Memória e bateria são as do computador que fez a captura.</sub>

## Aplicativos

Os aplicativos rodam em `advplc serve --apps`. Cada janela `/app/<nome>` é uma sessão
própria.

| | |
|---|---|
| ![Mini IDE: editor](docs/img/ide-01-editor.png) | ![Mini IDE: erro marcado](docs/img/ide-02-erro.png) |
| **Mini IDE X-Polio.** Editor CodeMirror com realce de X-Polio (`AdvCodeEditor`). | **Ctrl+S.** Salva o fonte, roda `advplc check --format json` e marca o erro na linha e coluna. |
| ![Mini IDE: terminal](docs/img/ide-03-terminal.png) | ![Monitor do sistema](docs/img/monitor-01.png) |
| **Terminal.** `AdvTerminal` (xterm.js com um pty real). | **Monitor do sistema.** Gauge de memória, carga da bateria e gráfico do load average, atualizados a cada 2 s. |

## Jogos

Menu em `/app/jogos` (Painel → Jogos), cinco jogos clássicos em X-Polio puro com
render em `PoHtml` e teclado via `OnKeyDown`:

| Jogo | Rota | Controles | Verificado em teste real |
|------|------|-----------|--------------------------|
| Tetris | `/app/jogo_tetris` | setas movem/giram, Espaço derruba, P pausa | peças caem e travam, pontos/linhas/nível/recorde atualizam |
| Bricks | `/app/jogo_bricks` | A/D ou setas, Espaço lança | raquete move, bola lança, tijolo quebrado pagou +15 |
| Gorila | `/app/jogo_gorila` | setas ângulo/força, Enter/Espaço lança | banana em parábola com vento, dano colateral -5 HP confirmado |
| Nibbles | `/app/jogo_nibbles` | setas/WASD, P pausa | movimento, spawn de comida, morte por parede e restart |
| Poker | `/app/jogo_poker` | 1-5 hold, D/Enter compra | mão de 4 espadas → hold → draw → flush pagou 6 créditos |

Os testes foram feitos jogando de verdade no browser (teclas sintéticas +
leitura do estado renderizado), incluindo piloto automático que guiou a cobra
do Nibbles até comer (score 15) e correção do Gorila: a banana podia ficar
presa em prédio/parede sem encerrar o lance — agora ejeta, conta contatos de
parede e tem watchdog de voo. Observação: o compilador `advplc` tem um bug de
codegen com `For...EndDo` dentro de `If` (usar `Next` em vez de `EndDo`).

## Tela de login do sistema instalado

![tuigreet no sistema instalado](docs/img/qemu-02-login.png)

<sub>Captura real: o disco virtual instalado pelo `instalador.prw` dá boot UEFI no QEMU, o
serviço `advos-primeiro-boot` cria o usuário e o greetd abre a tela de login.</sub>

---

## Baixar e gravar

A ISO 0.1.1 está na página de [Releases](https://github.com/peder1981/AdvOS/releases). Ela
vem dividida em duas partes, porque o GitHub limita cada arquivo a 2 GB:

```sh
cat advos-0.1.1-x86_64.iso.part-* > advos-0.1.1-x86_64.iso
sha256sum -c advos-0.1.1-x86_64.iso.sha256
```

Grave no pendrive. Troque `/dev/sdX` pelo pendrive: **tudo o que estiver nele será apagado**.

```sh
sudo dd if=advos-0.1.1-x86_64.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

### Pré-requisito no Chromebook

É preciso o firmware **UEFI Full ROM do MrChromebox**. A ISO também dá boot em BIOS
legado, mas o sistema instalado é só UEFI: usa systemd-boot e não grava variáveis EFI.

### Instalar

1. Ligue o Chromebook com o pendrive e pressione `Esc` para escolher o boot USB.
2. O AdvOS abre direto na área de trabalho, com o assistente de instalação numa aba.
3. Escolha o disco e preencha nome, usuário, senha, teclado e fuso.
4. Confirme. A cópia leva de 5 a 15 minutos.
5. Remova o pendrive, reinicie e entre com o seu usuário.

## Usar

| Ação | Como |
|------|------|
| Painel (Wi-Fi, Bluetooth, som, brilho, teclado, desligar...) | já aberto, ou **Pesquisar + Espaço** |
| Trocar de janela | clique na aba no topo, `Alt+Tab` ou a tecla "visão geral" |
| Terminal | **Pesquisar + Enter** |
| Fechar janela | **Pesquisar + Q** |
| Brilho, volume e mudo | teclas da fileira superior |
| Voltar, recarregar e tela cheia | teclas da fileira superior |

## Gerar a ISO

Requer Nix com flakes e o usuário no grupo `nix-users`.

```sh
make nix-cliente # uma vez: cliente Nix 2.28 (o daemon do sistema continua o mesmo)
make advplc      # opcional: recompila vendor/advplc a partir de ../AdvPP
make iso         # gera resultado-iso/iso/advos-0.1.1-x86_64.iso
```

## Testes

```sh
make unidade   # advplc check + testes de unidade X-Polio + telas do serve (tests/serve.sh)
make teste     # + ponta a ponta em QEMU/KVM: live gráfico, instalação automática, boot UEFI do disco
```

O `make teste` passou com a ISO publicada (`E2E-OK`). Na fase 2, o `instalador.prw`
particiona, formata e instala o sistema num disco virtual de 24 GB e devolve
`ADVOS-INSTALL-RC=OK`.

## Periféricos

| Periférico | Como é atendido | Estado |
|------------|-----------------|--------|
| Wi-Fi Realtek RTL8822CE | `rtw88` + firmware + NetworkManager, pelo painel | driver e firmware confirmados no aparelho; conexão pelo painel ainda não testada nele |
| Bluetooth RTL8822CU | `btrtl` + BlueZ, pareamento pelo painel | não testado no aparelho |
| Touchpad ELAN (I2C) | libinput via sway: toque para clicar, rolagem natural | detectado no aparelho; gestos não testados |
| Teclado e fileira superior | o sway trata F1..F10 e as teclas multimídia | não testado no aparelho |
| Vídeo AMD (Radeon Vega 3) | `amdgpu` no initrd | — |
| Áudio (ACP3x + RT5682 + amplificador) | PipeWire + UCM `acp3xalc5682m98` (oficial) e `acp3xalc5682101` (comunidade) | **não testado no aparelho** |
| eMMC | `sdhci_pci`/`mmc_block` no initrd, TRIM semanal, swap em zram | — |
| Bateria, tampa e suspensão | sysfs no painel; o logind suspende ao fechar a tampa | — |

## Estrutura

| Caminho | Conteúdo |
|---------|----------|
| `src/painel.prw` | Painel e área de trabalho |
| `src/instalador.prw` | Assistente de instalação |
| `src/comum.prw` | Rotinas comuns: execução sem shell, parsing do `lsblk`/`nmcli`, validações |
| `src/apps/ide.prw` | Mini IDE X-Polio (editor + terminal) |
| `src/apps/monitor.prw` | Monitor do sistema |
| `src/apps/james.prw` | James: chat de texto e voz — backend `llama` (llama-server) ou `asm` (binário NASM via shim), autostart no boot |
| `src/apps/jogos.prw` + `jogo_*.prw` | Menu e os cinco jogos clássicos (Tetris, Bricks, Gorila, Nibbles, Poker) |
| `sessao/` | Scripts de sessão (`advos-session`, `advos-painel`, `advos-abrir`, `advos-james`) e `sway.conf` |
| `nix/hardware-vilboz.nix` | Tudo o que é específico do Chromebook |
| `nix/base.nix` | Comum ao live e ao sistema instalado |
| `nix/instalado.nix` | Sistema do disco (genérico, vai pronto dentro da ISO) |
| `nix/live.nix` | ISO live e serviço do instalador |
| `nix/pacote.nix` | Pacote `advos`: advplc, fontes, scripts de sessão |
| `tests/` | Testes de unidade (X-Polio), do serve e ponta a ponta (QEMU) |
| `vendor/advplc` | Binário do AdvPP v4.12.1 (ver `vendor/advplc.rev`) |
| `docs/` | Documentação completa (`AdvOS.md` / `AdvOS.pdf`) e capturas |

## Documentação

O PDF [docs/AdvOS.pdf](docs/AdvOS.pdf) cobre a arquitetura, o boot, o instalador por dentro,
cada módulo X-Polio e Nix, a segurança, os testes e as armadilhas resolvidas. A fonte é
[docs/AdvOS.md](docs/AdvOS.md); para regenerar o PDF, rode `make pdf`.

## Licença

Copyright 2026 Peder Munksgaard.

Distribuído sob a [Licença GNU AGPLv3](LICENSE).
