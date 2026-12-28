{
  config,
  pkgs,
  ...
}:
# NixOS only. Import this module in a host to add the Umbriel compositor with the Noctalia shell as a
# session choice in the display manager. The module keeps the Noctalia and Umbriel defaults and does not
# change the default session. A host sets services.displayManager.defaultSession itself.
{
  programs.noctalia = {
    enable = true; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia.enable
    recommendedServices.enable = true; # NetworkManager, Bluetooth, UPower, and a power profile service. https://search.nixos.org/options?channel=unstable&show=programs.noctalia.recommendedServices.enable
    systemd = {
      enable = true; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia.systemd.enable
      target = "umbriel-session.target"; # Start the shell only in the Umbriel session, not in GNOME or Sway. https://search.nixos.org/options?channel=unstable&show=programs.noctalia.systemd.target
    }; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia.systemd
  }; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia

  programs.umbriel.enable = true; # https://search.nixos.org/options?channel=unstable&show=programs.umbriel.enable

  systemd.user.services.noctalia.environment.LC_TIME = "en_US.UTF-8"; # The system time locale is Norwegian, which prints the weekday in Norwegian. https://search.nixos.org/options?channel=unstable&show=systemd.user.services

  # The Umbriel session has no input method daemon, so start ibus here. GNOME starts its own.
  systemd.user.services.ibus-daemon = {
    description = "IBus input method daemon"; # https://search.nixos.org/options?channel=unstable&show=systemd.user.services
    partOf = [ "umbriel-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.lib.getExe' config.i18n.inputMethod.package "ibus-daemon"} --replace --xim";
      Restart = "on-failure";
    };
    wantedBy = [ "umbriel-session.target" ];
  };

  home-manager.users."${config.system.primaryUser}".xdg.configFile = {
    # Noctalia reads every TOML file in ~/.config/noctalia. The Settings window writes to
    # ~/.local/state/noctalia/settings.toml, which overrides these declarative values.
    "noctalia/config.toml".source = (pkgs.formats.toml { }).generate "noctalia-config.toml" {
      wallpaper.default.path = "${pkgs.nixos-artwork.wallpapers.nineish-catppuccin-macchiato.gnomeFilePath
      }"; # The Sway wallpaper from modules/sway.nix.
      widget.clock.format = "{:%a %Y-%m-%d %H:%M:%S}"; # The Sway Waybar clock format. https://docs.noctalia.dev/noctalia/v5.0.1/bar/widgets/clock/
    };
    # A user configuration replaces the packaged Umbriel configuration, so include the packaged one to keep
    # its keybinds and rules. The including file is applied last, so the output scale wins.
    # https://docs.noctalia.dev/umbriel/configuration/#include
    "umbriel/config.toml".source = (pkgs.formats.toml { }).generate "umbriel-config.toml" {
      include.files = [ "${config.programs.umbriel.package}/share/umbriel/config.toml" ];
      output."eDP-1".scale = 1.5; # The built-in display at 150 percent. Run `umbriel outputs` to confirm the connector name. https://docs.noctalia.dev/umbriel/outputs/
    };
  }; # https://nix-community.github.io/home-manager/options.xhtml#opt-xdg.configFile
}
