#!/usr/bin/env bash
# Teste ponta a ponta do AdvOS em QEMU/KVM.
#   Fase 1: o live inicia a sessão gráfica (sway + painel + instalador) -> captura de tela.
#   Fase 2: o live instala sozinho num disco virtual usando instalador.prw.
#   Fase 3: o disco instalado inicia em UEFI, cria o usuário e chega ao login -> captura.
# Uso: tests/e2e.sh        (requer acesso ao daemon do Nix e /dev/kvm)
set -euo pipefail
cd "$(dirname "$0")/.."

# Fora do projeto: o flake "path:" copia o diretório inteiro para o /nix/store.
# Em disco, não em tmpfs: o disco virtual passa de 3 GB.
T=${ADVOS_E2E_DIR:-$HOME/.cache/advos-e2e}
OVMF=${OVMF:-/usr/share/ovmf/OVMF.fd}
mkdir -p "$T"

"${NIX:-nix}" build "path:.#iso" -o resultado-iso
"${NIX:-nix}" build "path:.#teste-boot" -o resultado-teste-boot
ISO=$(echo resultado-iso/iso/*.iso)
CMDLINE=$(cat resultado-teste-boot/cmdline)

qemu() { # exec: $! é o PID do próprio QEMU (senão o kill mata só o subshell)
  exec qemu-system-x86_64 -enable-kvm -cpu host -m 4096 -smp 4 -vga virtio \
    -device virtio-tablet-pci -display none -monitor "unix:$T/monitor.sock,server,nowait" "$@"
}
espera() { # espera <arquivo> <texto> <segundos>
  for _ in $(seq "$3"); do grep -aq "$2" "$1" 2>/dev/null && return 0; sleep 1; done
  return 1
}
tela() { # tela <arquivo.ppm>
  # Sem GPU, o Chromium na VM às vezes não repinta a janela até haver
  # entrada: mexe o mouse antes de capturar.
  for p in "400 300" "600 400" "700 450"; do
    echo "mouse_move $p" | socat - "UNIX-CONNECT:$T/monitor.sock" >/dev/null; sleep 1
  done
  sleep 2
  echo "screendump $1" | socat - "UNIX-CONNECT:$T/monitor.sock" >/dev/null
  sleep 2
  echo "captura: $1"
}
falha() { echo "FALHOU: $*"; exit 1; }

echo "== Fase 1: sessão gráfica do live"
qemu -cdrom "$ISO" -kernel resultado-teste-boot/kernel -initrd resultado-teste-boot/initrd \
  -append "$CMDLINE console=ttyS0,115200" -serial "file:$T/fase1.log" &
PID=$!
espera "$T/fase1.log" "Started.*greetd.service" 300 || { kill $PID; falha "greetd não subiu no live"; }
sleep 60 # sway + chromium + advplc serve
tela "$T/fase1-live.ppm"
kill $PID; wait $PID 2>/dev/null || true

echo "== Fase 2: instalação automática pelo instalador.prw"
rm -f "$T/disco.qcow2"
qemu-img create -q -f qcow2 "$T/disco.qcow2" 24G
timeout 2400 qemu-system-x86_64 -enable-kvm -cpu host -m 4096 -smp 4 -display none -no-reboot \
  -cdrom "$ISO" -kernel resultado-teste-boot/kernel -initrd resultado-teste-boot/initrd \
  -append "$CMDLINE console=ttyS0,115200 advos.autoinstall=/dev/vda" \
  -drive "file=$T/disco.qcow2,if=virtio" -serial "file:$T/fase2.log" || true
grep -a "ADVOS-INSTALL-RC=" "$T/fase2.log" || falha "instalador não terminou (ver $T/fase2.log)"
grep -aq "ADVOS-INSTALL-RC=OK" "$T/fase2.log" || falha "instalação retornou erro"

echo "== Fase 3: boot UEFI do disco instalado"
cp "$OVMF" "$T/ovmf.fd"
qemu -bios "$T/ovmf.fd" -drive "file=$T/disco.qcow2,if=virtio" -serial "file:$T/fase3.log" &
PID=$!
espera "$T/fase3.log" "ADVOS-PRIMEIRO-BOOT-OK" 300 || { kill $PID; falha "primeiro boot não criou o usuário"; }
sleep 20 # tuigreet
tela "$T/fase3-login.ppm"
kill $PID; wait $PID 2>/dev/null || true

echo "E2E-OK — capturas em $T"
