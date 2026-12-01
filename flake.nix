{
  description = "AdvOS — sistema para o Lenovo 100e Gen 3 (Vilboz) com interface em AdvPL/TLPP (AdvPP)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";
  # Payload do James (backend asm, ~2.4 GB): fora do repo porque .asmbin
  # nao cabe no git. Populado por tools/preparar-james.sh. Path absoluto
  # porque input `path:` relativo nao pode sair da arvore da flake.
  inputs.james-payload = {
    url = "path:/home/peder/Projetos/advos-james";
    flake = false;
  };

  outputs = { nixpkgs, james-payload, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      advos = pkgs.callPackage ./nix/pacote.nix { inherit james-payload; };

      instalado = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit advos; };
        modules = [ ./nix/instalado.nix ];
      };
      alvo = instalado.config.system.build.toplevel;

      live = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit advos alvo; };
        modules = [ ./nix/live.nix ];
      };
      lc = live.config;
    in
    {
      nixosConfigurations = { inherit instalado live; };
      packages.${system} = {
        inherit advos alvo;
        iso = lc.system.build.isoImage;
        default = lc.system.build.isoImage;
        # Kernel/initrd/cmdline do live, para o teste boot direto no QEMU
        teste-boot = pkgs.runCommand "advos-teste-boot" { } ''
          mkdir $out
          ln -s ${lc.system.build.kernel}/${lc.system.boot.loader.kernelFile} $out/kernel
          ln -s ${lc.system.build.initialRamdisk}/${lc.system.boot.loader.initrdFile} $out/initrd
          echo "init=${lc.system.build.toplevel}/init ${toString lc.boot.kernelParams}" > $out/cmdline
        '';
      };
    };
}
