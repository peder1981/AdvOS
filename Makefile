ADVPP ?= ../AdvPP
# O nixpkgs 25.05 precisa de um Nix mais novo que o 2.18 para avaliar a ISO;
# `make nix-cliente` baixa um cliente novo (o daemon do sistema continua o mesmo).
NIX ?= $(if $(wildcard .nix-cliente/bin/nix),.nix-cliente/bin/nix,nix)

MD2PDF ?= $(HOME)/.config/md2pdf/md2pdf.py

.PHONY: advplc nix-cliente iso unidade teste pdf

# Recompila o advplc (sem CGO) a partir do checkout do AdvPP
advplc:
	cd $(ADVPP) && CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o $(CURDIR)/vendor/advplc ./cmd/advplc
	git -C $(ADVPP) rev-parse --short HEAD > vendor/advplc.rev

nix-cliente:
	nix build "$$(nix eval --raw --impure --expr '(builtins.getFlake (toString ./.)).inputs.nixpkgs.outPath')#nixVersions.nix_2_28.out" -o .nix-cliente

iso:
	$(NIX) build "path:.#iso" -o resultado-iso -L
	@ls -lh resultado-iso/iso/

unidade:
	vendor/advplc check src/instalador.prw src/painel.prw
	vendor/advplc run tests/unidade.prw | grep -q UNIDADE-OK && echo UNIDADE-OK
	tests/serve.sh

teste: unidade
	NIX=$(NIX) tests/e2e.sh

# docs/AdvOS.pdf (template jmpm). O md2pdf converte a partir de .pdf-fonte/ (gitignored),
# com caminhos de imagem absolutos.
pdf:
	mkdir -p .pdf-fonte
	sed 's#](img/#]($(CURDIR)/docs/img/#' docs/AdvOS.md > .pdf-fonte/AdvOS.md
	python3 $(MD2PDF) -t jmpm --cover -o docs/AdvOS.pdf .pdf-fonte/AdvOS.md
