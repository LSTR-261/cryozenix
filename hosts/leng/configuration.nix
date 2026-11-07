{pkgs, inputs, config, ...}:{
  imports = [
    ./disko.nix
    ./hardware.nix
    ./services
    inputs.agenix.nixosModules.default
    inputs.copyparty.nixosModules.default
  ];
  stylix.enable = true;
  stylix = {
    # base16Scheme = "${pkgs.base16-schemes}/share/themes/black-metal-bathory.yaml";
    polarity = "dark";
    fonts = {
      monospace.name = "Maple Mono NF";
      monospace.package = pkgs.maple-mono.NF;
    };
  };
  programs.nh.enable = true;
  services.openssh.enable = true;
  services.openssh.settings.PasswordAuthentication = false;
  programs.mosh.enable = true;
  programs.nix-ld.enable = true;

  environment.systemPackages = with pkgs; [
    btop-cuda
  ];
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  system.stateVersion = "26.05";
}
