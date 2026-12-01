#!/bin/sh
# Popula ../advos-james/ com o backend asm do James a partir do checkout
# llm.asm. Os .asmbin (~2.4 GB) nao vao para o git — este script e o
# caminho oficial para prepara-los antes de `nix build .#iso` (o flake
# falha na avaliacao se ../advos-james nao existir).
#
# Uso: tools/preparar-james.sh [dir-do-llm.asm]   (default: ../llm.asm)
set -e
LLASM="${1:-../llm.asm}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DST="$ROOT/../advos-james"

[ -d "$LLASM" ] || { echo "ERRO: checkout llm.asm nao encontrado em $LLASM" >&2; exit 1; }
mkdir -p "$DST"

cp -L "$LLASM/build/asm-llm-lfm3" "$DST/asm-llm-lfm3"
cp "$LLASM/tools/asmllm_server.py" "$DST/asmllm_server.py"

# Modelos: resolve os symlinks de models/ para os arquivos reais nos worktrees.
for par in text:lfm3-omni-2b-text-q8_0 audio:lfm3-audio-in codec:lfm3-codec; do
	dst="${par%%:*}"; src="${par##*:}"
	srcfile=$(readlink -f "$LLASM/models/$src.asmbin" 2>/dev/null || true)
	[ -n "$srcfile" ] && [ -f "$srcfile" ] || {
		echo "ERRO: $src.asmbin ausente em $LLASM/models/ (worktrees lfm3-* presentes?)" >&2
		exit 1
	}
	cp -L "$srcfile" "$DST/$dst.asmbin"
done

echo "OK: payload James em $DST"
ls -lh "$DST"
