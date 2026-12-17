{
  assets,
  resvg,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "plymouth-theme-nixos-retro";
  version = "1.0.0";

  dontConfigure = true;
  dontUnpack = true;

  nativeBuildInputs = [ resvg ];

  buildPhase = ''
    runHook preBuild
    for asset in dialog dot strip; do
      resvg "${assets}/plymouth-theme/$asset.svg" "$asset.png"
    done
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    themeDirectory="$out/share/plymouth/themes/nixos-retro"
    mkdir --parents "$themeDirectory"
    cp -- *.png "$themeDirectory/"
    cp ${assets}/plymouth-theme/background.png "$themeDirectory/background.png"
    cp ${assets}/plymouth-theme/foreground.png "$themeDirectory/foreground.png"
    cp ${./nixos-retro.script} "$themeDirectory/nixos-retro.script"
    substitute ${./nixos-retro.plymouth} "$themeDirectory/nixos-retro.plymouth" \
      --subst-var-by THEME_DIRECTORY "$themeDirectory"
    runHook postInstall
  '';
}
