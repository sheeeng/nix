{ ... }:
# NixOS only. Import this module in a host to add the Umbriel compositor with the Noctalia shell as a
# session choice in the display manager. The module keeps the Noctalia and Umbriel defaults and does not
# change the default session. A host sets services.displayManager.defaultSession itself.
{
  programs.noctalia = {
    enable = true; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia.enable
    recommendedServices.enable = true; # NetworkManager, Bluetooth, UPower, and a power profile service. https://search.nixos.org/options?channel=unstable&show=programs.noctalia.recommendedServices.enable
  }; # https://search.nixos.org/options?channel=unstable&show=programs.noctalia

  programs.umbriel.enable = true; # https://search.nixos.org/options?channel=unstable&show=programs.umbriel.enable
}
