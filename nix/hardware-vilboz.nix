# Lenovo 100e Gen 3 Chromebook — placa Google Vilboz (família zork,
# AMD Picasso/Dali 3015e), firmware UEFI MrChromebox.
# Hardware levantado no boot real do tuiOS-Prime (Joplin, 2026-10-04).
{ pkgs, ... }:

let
  # Áudio: ACP3x + RT5682 + amplificador. O alsa-ucm-conf oficial já traz a
  # variante MAX98357 (acp3xalc5682m98); a variante RT1015 (acp3xalc5682101)
  # só existe no repositório da comunidade (WeirdTreeThing, BSD-3).
  ucmCros = pkgs.fetchFromGitHub {
    owner = "WeirdTreeThing";
    repo = "chromebook-ucm-conf";
    rev = "db9605e8d9cedea3657743c18fca862c05b59082";
    hash = "sha256-DUJrOy8FAtYK0alhWvWN504C6+3X7krnr+ETEeXtRS0=";
  };
  ucm2 = pkgs.runCommand "advos-ucm2" { } ''
    cp -r ${pkgs.alsa-ucm-conf}/share/alsa/ucm2 $out
    chmod -R u+w $out
    mkdir -p $out/conf.d/acp3xalc5682101
    cp ${ucmCros}/picasso/acp3xalc5682101/* $out/conf.d/acp3xalc5682101/
  '';
in
{
  # Kernel LTS padrão do NixOS 25.05 (6.12): mesma série que já rodou
  # Wi-Fi e touchpad neste aparelho no FreeXP.
  hardware.enableRedistributableFirmware = true; # rtw88 8822c, rtl_bt, amdgpu
  hardware.cpu.amd.updateMicrocode = true;

  boot.initrd.availableKernelModules = [
    "xhci_pci" "sdhci_pci" "sdhci_acpi" "mmc_block" "nvme" "usb_storage" "uas" "sd_mod"
  ];
  boot.initrd.kernelModules = [ "amdgpu" ]; # tela certa desde o início do boot

  hardware.graphics.enable = true;
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # Som: PipeWire + UCM do Chromebook
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  environment.variables.ALSA_CONFIG_UCM2 = "${ucm2}";
  systemd.user.services.pipewire.environment.ALSA_CONFIG_UCM2 = "${ucm2}";
  systemd.user.services.wireplumber.environment.ALSA_CONFIG_UCM2 = "${ucm2}";

  # eMMC: TRIM semanal; swap em RAM comprimida (4 GB de RAM, eMMC lento).
  services.fstrim.enable = true;
  zramSwap.enable = true;

  # Energia: tampa fecha = suspende; botão liga/desliga = desliga.
  services.logind.lidSwitch = "suspend";
}
