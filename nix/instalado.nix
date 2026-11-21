# Sistema instalado no disco. É genérico (partições por rótulo, usuário criado
# no primeiro boot), por isso vai pronto dentro da ISO e o instalador só o copia.
{ pkgs, ... }:

{
  imports = [ ./base.nix ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/advos-root";
    fsType = "ext4";
    options = [ "noatime" ];
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/ADVOS-ESP";
    fsType = "vfat";
    options = [ "umask=0077" ];
  };

  # UEFI (firmware MrChromebox). Sem gravar variáveis EFI: o systemd-boot
  # também se instala em EFI/BOOT/BOOTX64.EFI, que o firmware acha sozinho.
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 5;
  };
  boot.loader.efi.canTouchEfiVariables = false;
  boot.loader.timeout = 2;

  # Disco virtio do teste em QEMU (o eMMC do Chromebook já está em hardware-vilboz.nix)
  boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" ];

  networking.hostName = "advos";
  time.timeZone = null; # definido no primeiro boot (timedatectl)
  users.mutableUsers = true;

  # Bloqueia a tela ao suspender e após 10 min parado
  environment.etc."sway/config.d/50-advos-bloqueio.conf".text = ''
    exec swayidle -w timeout 600 'swaylock -f -c 1f4e79' before-sleep 'swaylock -f -c 1f4e79'
  '';

  # Primeiro boot: cria o usuário a partir do que o instalador gravou e apaga o arquivo.
  systemd.services.advos-primeiro-boot = {
    description = "AdvOS: cria o usuário definido no instalador";
    wantedBy = [ "multi-user.target" ];
    before = [ "greetd.service" ];
    after = [ "systemd-timedated.service" ];
    unitConfig.ConditionPathExists = "/var/lib/advos/usuario.conf";
    serviceConfig.Type = "oneshot";
    path = with pkgs; [ shadow coreutils gnused systemd ];
    script = ''
      set -eu
      f=/var/lib/advos/usuario.conf
      v() { sed -n "s/^$1=//p" "$f" | head -n1; }
      login=$(v login)
      id "$login" >/dev/null 2>&1 || useradd -m -c "$(v nome)" \
        -G wheel,networkmanager,video,audio,input -s /run/current-system/sw/bin/bash "$login"
      printf '%s:%s\n' "$login" "$(v senha)" | chpasswd
      timedatectl set-timezone "$(v fuso)" || true
      v teclado > /var/lib/advos/teclado
      chmod 644 /var/lib/advos/teclado
      rm -f "$f"
      # Marcador para o teste automatizado (porta serial do QEMU)
      if [ -w /dev/ttyS0 ]; then echo ADVOS-PRIMEIRO-BOOT-OK > /dev/ttyS0 || true; fi
    '';
  };

  system.stateVersion = "25.05";
}
