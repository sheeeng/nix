# NixOS Retro Plymouth Theme

This package contains the local Plymouth script, graphics, and package definition.
It does not fetch or import the reference theme during evaluation or builds.
The shared Linux configuration selects it for `fw13`, `p14s`, and `p50`.

## Layout

The blue background fills the display. The transparent emblem and title layer
scales proportionally to fit the display. The layout has no fixed display aspect
ratio, cropped lettering, or black bars. The loading strip spans the display width.

Plymouth centers connected displays within a shared canvas. With different display
sizes, the title and dialog fit the smallest common visible area. The strip follows
the bottom of that area. It can appear above the bottom edge on larger displays.

The password dialog uses the prompt supplied by Plymouth. Orange dots represent
entered characters. The visible dot count stops at the field width. Plymouth
retains the complete input, including characters beyond that count.
Backspace removes visible dots. Normal display clears the dialog.
The script also supports text questions and messages.

## Build and Activate

Build the graphics package on Linux or Apple Silicon macOS:

```shell
nix build .#plymouth-theme
```

The build converts the local SVG graphics to PNG with `resvg`.
It installs all graphics and the script under
`share/plymouth/themes/nixos-retro`.

On the target Linux host, prepare the next boot:

```shell
sudo nixos-rebuild boot --flake .
```

Reboot to check the animation and disk password prompt.
Keep the previous boot generation available until this check passes.
Press Escape to switch to the Plymouth text display if necessary.

## Artwork and Attribution

The visual reference is [nilp0inter's Plymouth Theme][reference-theme].
The input image is `theme/boot-base.png` at revision
`7c64b9ec51282478661c07469d4dc28b53d0f6f2`.
The wallpaper background originates from [Project_7][project-seven] by Max_34,
also known as maxik34. Project_7 distributes its recreations under
[Creative Commons Attribution 4.0 International][artwork-license].

Project_7 credits Microsoft and the Windows Design Team for the original
concepts, and Chuck Anderson and Erik Attkisson for the original wallpapers.
NixOS branding belongs to its respective creators.

The built-in image generation tool prepared the local PNG layers from the
reference image. It removed the small Linux label, reconstructed a separate
background, and extracted the emblem and NixOS title onto a transparent layer.
These layers are modified artwork. They are not unmodified upstream exports.
The Plymouth script and SVG interface graphics are implemented locally.

[artwork-license]: https://creativecommons.org/licenses/by/4.0/
[project-seven]: https://github.com/maxik34/Project_7
[reference-theme]: https://github.com/nilp0inter/plymouth-theme-win98se-inspired-nixos-theme/tree/7c64b9ec51282478661c07469d4dc28b53d0f6f2
