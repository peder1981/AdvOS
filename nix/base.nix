# Comum ao live e ao sistema instalado: hardware, rede, sessão gráfica
# (greetd -> sway -> painel X-Polio) e programas.
{ pkgs, lib, advos, ... }:

{
  imports = [ ./hardware-vilboz.nix ];

  # O daemon Nix 2.18 da máquina de build rejeita subcaminhos de pacote
  # ("/nix/store/...-modules-shrunk/lib") no closureInfo do initrd. O fecho
  # de um subcaminho está contido no do pacote inteiro: usa a raiz.
  nixpkgs.overlays = [
    (final: prev: {
      closureInfo = { rootPaths }: prev.closureInfo {
        rootPaths = map (p:
          let
            s = toString p;
            rel = lib.removePrefix "/nix/store/" s;
          in
          if rel != s then builtins.substring 0 (11 + builtins.stringLength (builtins.head (lib.splitString "/" rel))) s else p
        ) rootPaths;
      };
    })
  ];

  networking.networkmanager.enable = true;
  networking.wireless.enable = lib.mkForce false; # o NetworkManager cuida do Wi-Fi

  # Leveza: cortes de padrões do NixOS que não servem a este aparelho.
  services.speechd.enable = false; # leitor de tela + vozes MBROLA (~650 MB)
  nixpkgs.flake.setFlakeRegistry = false; # cópia do nixpkgs no registro (~180 MB)
  nixpkgs.flake.setNixPath = false;

  i18n.defaultLocale = "pt_BR.UTF-8";
  console.keyMap = "br-abnt2";

  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    extraPackages = [ ]; # o padrão traz foot/dmenu/swaylock/swayidle; listados abaixo os usados
  };

  environment.systemPackages = with pkgs; [
    advos
    chromium
    foot
    wtype
    brightnessctl
    swaylock
    swayidle
    wireplumber # wpctl
    alsa-utils # speaker-test, alsactl
    bluez # bluetoothctl
    networkmanager # nmcli
    curl
    python3 # shim asmllm_server.py (backend=asm do James)
  ];

  fonts.packages = with pkgs; [ noto-fonts noto-fonts-color-emoji ];

  services.greetd = {
    enable = true;
    settings.default_session.command =
      "${pkgs.greetd.tuigreet}/bin/tuigreet --time --remember --asterisks "
      + "--greeting 'Bem-vindo ao AdvOS' --cmd ${advos}/bin/advos-session";
  };

  # Brilho da tela sem root (brightnessctl usa o grupo video)
  services.udev.packages = [ pkgs.brightnessctl ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  documentation.nixos.enable = false;
}
