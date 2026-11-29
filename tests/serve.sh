#!/usr/bin/env bash
# Sobe painel e instalador com `advplc serve` e confere que a primeira
# interação é uma tela para o usuário (menu/diálogo), não o programa terminando.
set -euo pipefail
cd "$(dirname "$0")/.."
confere() { # confere <fonte> <porta> <tipo-esperado>
  vendor/advplc serve "src/$1" --port "$2" >/dev/null 2>&1 &
  local pid=$! ev
  for _ in $(seq 50); do curl -sf -o /dev/null "http://localhost:$2/" && break; sleep 0.1; done
  ev=$(timeout 5 curl -sN "http://localhost:$2/events?s=t" | grep -m1 -o '"type":"\(menu\|dialog\|input\|done\|error\|ui\)"' | head -1 || true)
  kill $pid
  [ "$ev" = "\"type\":\"$3\"" ] || { echo "FALHOU $1: primeiro evento $ev, esperado $3"; exit 1; }
  echo "ok $1 -> $3"
}
unset ADVOS_DISCO
confere instalador.prw 18701 ui
confere painel.prw 18702 ui
# Painel não pode depender de comando de sistema que trava (ex.: bluetoothctl
# sem adaptador espera para sempre): com um bluetoothctl que nunca responde,
# a tela ainda tem de montar.
F=$(mktemp -d)
printf '#!/bin/sh\nsleep 600\n' > "$F/bluetoothctl"; chmod +x "$F/bluetoothctl"
PATH="$F:$PATH" vendor/advplc serve src/painel.prw --port 18708 >/dev/null 2>&1 &
pid=$!
for _ in $(seq 50); do curl -sf -o /dev/null http://localhost:18708/ && break; sleep 0.1; done
ev=$(timeout 5 curl -sN "http://localhost:18708/events?s=bt" | grep -m1 -o '"op":"mount"' || true)
kill $pid; pkill -f "$F/bluetoothctl" || true; rm -rf "${F:?}"
[ -n "$ev" ] || { echo "FALHOU painel: não montou com bluetoothctl travado"; exit 1; }
echo "ok painel monta mesmo com bluetoothctl travado"

# Apps X-Polio: cada um tem de montar a tela (op mount).
ADVPP_APPS_DIR=$PWD/src/apps vendor/advplc serve --apps src/apps --port 18703 >/dev/null 2>&1 &
pid=$!
for _ in $(seq 50); do curl -sf -o /dev/null http://localhost:18703/app/ide && break; sleep 0.1; done
for a in ide monitor james jogos jogo_tetris jogo_bricks jogo_gorila jogo_nibbles jogo_poker; do
  ev=$(timeout 5 curl -sN "http://localhost:18703/events?s=t$a&app=$a" | grep -m1 -o '"op":"mount"' || true)
  [ -n "$ev" ] || { kill $pid; echo "FALHOU app $a"; exit 1; }
  echo "ok app $a -> mount"
done
kill $pid
echo SERVE-OK
