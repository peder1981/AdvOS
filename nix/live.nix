# ISO live + instalador. Inicia direto na sessão gráfica com o painel e o
# assistente de instalação abertos.
{ config, lib, pkgs, modulesPath, advos, alvo, ... }:

let
  pathInstalador = with pkgs; [
    util-linux gptfdisk parted dosfstools e2fsprogs systemd coreutils advos
    config.system.build.nixos-install pkgs.nixos-enter config.nix.package
  ];
in
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
    ./base.nix
  ];

  image.baseName = lib.mkForce "advos-0.1.2-x86_64";
  isoImage = {
    volumeID = "ADVOS";
    appendToMenuLabel = " — AdvOS";
    squashfsCompression = "zstd -Xcompression-level 15";
    # O sistema a instalar vai pronto na mídia: instalação offline, sem compilar nada.
    storeContents = [ alvo ];
  };
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # O perfil installation-cd-minimal desliga fontconfig, ícones e MIME: sem
  # isso o Chromium do live abre as telas X-Polio sem nenhum texto.
  fonts.fontconfig.enable = lib.mkForce true;
  xdg.icons.enable = lib.mkForce true;
  xdg.mime.enable = lib.mkForce true;

  environment.etc."advos/sistema-alvo".text = "${alvo}";
  environment.etc."advos/live".text = "";

  users.users.advos = {
    isNormalUser = true;
    description = "AdvOS (live)";
    extraGroups = [ "wheel" "networkmanager" "video" "audio" "input" ];
    initialHashedPassword = "";
  };
  services.greetd.settings.initial_session = {
    user = "advos";
    command = "${advos}/bin/advos-session";
  };

  # Assistente de instalação: precisa de root (particionar/formatar).
  # Escuta só em localhost.
  systemd.services.advos-instalador = {
    description = "AdvOS: assistente de instalação (PO-UI em localhost:8687)";
    wantedBy = [ "multi-user.target" ];
    path = pathInstalador;
    environment = {
      HOME = "/root";
      ADVOS_INSTALADOR = "${advos}/share/advos/instalador.prw";
    };
    serviceConfig = {
      ExecStart = "${advos}/bin/advplc serve ${advos}/share/advos/instalador.prw --port 8687";
      # /run/advos-instalador (0700): arquivo temporário com os dados da instalação
      RuntimeDirectory = "advos-instalador";
      RuntimeDirectoryMode = "0700";
      WorkingDirectory = "/root";
      Restart = "on-failure";
    };
  };

  # Instalação automática para o teste em QEMU. Só roda com
  # "advos.autoinstall=<disco>" na linha de comando do kernel.
  systemd.services.advos-autoinstall = {
    description = "AdvOS: instalação automática (teste)";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    unitConfig.ConditionKernelCommandLine = "advos.autoinstall";
    path = pathInstalador ++ [ pkgs.gnugrep ];
    serviceConfig = {
      Type = "oneshot";
      StandardOutput = "journal+console";
      StandardError = "journal+console";
    };
    script = ''
      disco=$(grep -o 'advos.autoinstall=[^ ]*' /proc/cmdline | cut -d= -f2)
      cd /root
      ADVOS_DISCO="$disco" ADVOS_LOGIN=teste ADVOS_SENHA=teste123 \
        ${advos}/bin/advplc run ${advos}/share/advos/instalador.prw
      echo "ADVOS-INSTALL-RC=$(cat /run/advos-autoinstall.rc 2>/dev/null || echo SEM-RC)"
      systemctl poweroff
    '';
  };

  system.stateVersion = "25.05";
}
