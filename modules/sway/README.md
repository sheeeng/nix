# Sway Module Credits

## Lock Screen Images

The lock screen images live in the [Nix Assets Repository][nix-assets]. Its
README records the source and the license notes of each image.

## Themes

The desktop uses the Catppuccin Macchiato flavor. The projects below use the MIT license. Their license notice is in
[`LICENSE-catppuccin`][catppuccin-license], which stays with the stylesheet.

| File or setting | Source |
| --- | --- |
| `swaync-macchiato.css` | [Catppuccin for SwayNotificationCenter][catppuccin-swaync], compiled from its SCSS source with another font |
| `programs.swaylock.settings` in `../sway.nix` | [Catppuccin for swaylock][catppuccin-swaylock] |
| `colors` in `../sway.nix` | [Catppuccin for i3][catppuccin-i3] |

[catppuccin-i3]: https://github.com/catppuccin/i3
[catppuccin-swaylock]: https://github.com/catppuccin/swaylock
[catppuccin-swaync]: https://github.com/catppuccin/swaync
[catppuccin-license]: LICENSE-catppuccin
[nix-assets]: https://github.com/sheeeng/nix-assets
