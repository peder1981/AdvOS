# Jogos clássicos em X-Polio para o AdvOS

Jogos estilo QBasic (Gorilla, Nibbles) + Tetris, Breakout e Poker,
tudo em X-Polio executado dentro do AdvOS. Renderização ANSI em
AdvTerminal (xterm.js + pty real), input por tecla via novo native
`ConKey` do AdvPP.

## Arquitetura

```
apps/jogos.prw (menu X-Polio)
   └─ AdvTerminal():New(pg, "advplc", {"run", "/usr/share/advos/games/tetris.prw"})
         └─ pty → advplc run → ConOutRaw(ANSI) + ConKey()
```

- Cada jogo = `games/<nome>.prw` standalone (User Function Main), ANSI
  via ConOutRaw, loop com ConKey(timeout) + Sleep.
- Jogos rodam via `advplc run` (compila na hora) — startup ~1s aceitável;
  alternativa `advplc exec` com bytecode pré-compilado se simples.
- pacote.nix instala games/*.prw em share/advos/games/.

## Tasks

- **J1 (AdvPP)**: native `ConKey([nMs])` — lê 1 tecla do stdin, retorna
  string ("" se timeout/EOF); trata setas ESC[A-D como "UP"/"DOWN"/
  "LEFT"/"RIGHT"; raw mode via x/term + poll deadline. Rebuild
  vendor/advplc.
- **J2 (AdvOS infra)**: apps/jogos.prw menu + pacote.nix games/ +
  entrada no painel.
- **J3**: tetris.prw — 10×20, 7 peças, rotação, soft drop, linhas,
  níveis, game over. Teclas: ←→ mover, ↑/X girar, ↓ descer, espaço
  hard drop, P pause, Q sair.
- **J4**: bricks.prw — Breakout: pá, bola, tijolos coloridos, níveis,
  vidas. ←→/A D mover, P pause.
- **J5**: gorila.prw — Gorilla.bas fiel: 2 gorilas nos cantos, ângulo+
  força do arremesso de banana (estilo Scorched Earth), vento, física
  parabólica, turnos, HP. Turn-based → ideal p/ terminal.
- **J6**: nibbles.prw — snake fiel ao Nibbles.bas: grid, cobra,
  comida, velocidade progressiva, níveis, wrap? (original: morre na
  borda), game over. ←→↑↓ ou WASD.
- **J7**: poker.prw — Video Poker "Joys or Better" (5 cartas, hold,
  draw, pagamento por tabela, créditos). Turn-based, sem timer.
- **J8**: verificação — check/serve.sh em tudo, partida rápida de cada
  jogo via pty scriptado, docs.

## Verificação por jogo

Smoke test automatizado: rodar `advplc run games/x.prw` num pty
(script python pty ou `script -c`), enviar teclas, verificar ANSI
na tela + game over alcançável. Pelo menos: inicia, desenha, responde
a tecla, sem crash.

## Notas

- Sem acentos nos .prw? CP1252 sim, mas textos de jogo podem ser ASCII
  puro para compatibilidade ANSI (xterm.js UTF-8 ok, mas CP1252→UTF-8
  do compiler resolve; usar ASCII nos textos pra segurança).
- ConKey é o único cambio no AdvPP; se der problema, fallback: jogos
  turn-based por ConIn + ação por Enter (só gorila/poker servem bem).
