# Pacote "advos": compilador/VM AdvPP (advplc), programas X-Polio do sistema,
# scripts de sessão e configuração do sway.
{ lib, stdenv, runtimeShell, chromium, curl, sway, coreutils, procps, james-payload }:

stdenv.mkDerivation {
  pname = "advos";
  version = "0.1.2";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [ ../src ../vendor/advplc ../sessao ];
  };

  dontStrip = true; # binário Go já vem sem símbolos

  installPhase = ''
    runHook preInstall
    # Binário Go sem CGO, mas linkado dinamicamente (purego). patchelf corrompe
    # binários Go (segfault no ld.so): roda o binário intacto pelo carregador
    # da glibc do Nix.
    install -Dm755 vendor/advplc $out/libexec/advplc
    mkdir -p $out/bin
    cat > $out/bin/advplc <<EOS
    #!${runtimeShell}
    exec ${stdenv.cc.libc}/lib/ld-linux-x86-64.so.2 --library-path ${lib.getLib stdenv.cc.libc}/lib $out/libexec/advplc "\$@"
    EOS
    chmod 755 $out/bin/advplc

    install -Dm644 -t $out/share/advos src/*.prw
    install -Dm644 -t $out/share/advos/apps src/apps/*.prw
    install -Dm644 sessao/sway.conf $out/share/advos/sway.conf

    # Payload James (backend asm): input flake ../advos-james — fora do
    # repo porque os .asmbin (~2.4 GB) nao cabem no git. Preparado por
    # tools/preparar-james.sh; sem ele o flake nem avalia.
    install -Dm755 ${james-payload}/asm-llm-lfm3 $out/share/james/asm-llm-lfm3
    install -Dm644 ${james-payload}/asmllm_server.py $out/share/james/asmllm_server.py
    mkdir -p $out/share/james/models
    for m in text audio codec; do
      install -Dm644 ${james-payload}/$m.asmbin $out/share/james/models/$m.asmbin
    done

    for s in advos-session advos-painel advos-abrir advos-james; do
      substitute sessao/$s $out/bin/$s \
        --subst-var out \
        --replace-fail @path@ ${lib.makeBinPath [ chromium curl sway coreutils procps ]}
      chmod 755 $out/bin/$s
    done
    runHook postInstall
  '';

  meta.mainProgram = "advplc";
}
