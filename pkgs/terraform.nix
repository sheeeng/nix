# Download the official HashiCorp binary release instead of building from source.
# Building Terraform locally used to take 25+ minutes of CPU time per release
# because Windows Defender scans each compiled artifact during the build.
{ lib, pkgs }:
let
  terraformVersion = lib.trim (builtins.readFile ../.terraform-version);
  # The update-terraform-binary-version workflow updates the hashes with .terraform-version. To update
  # them by hand, run `nix store prefetch-file --unpack --json <url>` for each platform zip. A new
  # version with old hashes breaks the download. The workflow sed pattern matches lines indented with
  # exactly four spaces, so keep this attrset at four-space indentation and do not add any other
  # four-space-indented attrset with the same key names in this file.
  terraformHashes = {
    # keep-sorted start
    "aarch64-darwin" = "sha256-RHAKk9GznZO2p96FPvu6gB8uxGyhggePtqFGoUfX2fk=";
    "aarch64-linux" = "sha256-5eoiyKeAxoQoQElQ1cOCBWIDGv6H6/m6QEwtPZ3znuE=";
    "x86_64-darwin" = "sha256-+wMpXa0ZgcReVE/bQ8nbPUJyN6i+HZgboX8X2N8nzjM=";
    "x86_64-linux" = "sha256-yOCRvjTLf4CQeWSpSETtup0abUwCjjWHypJRKseaWak=";
    # keep-sorted end
  };
  terraformSystem = pkgs.stdenv.hostPlatform.system;
  # Nested to avoid matching the workflow sed pattern (four-space indent).
  terraformPlatform =
    let
      platformMap = {
        "aarch64-darwin" = "darwin_arm64";
        "aarch64-linux" = "linux_arm64";
        "x86_64-darwin" = "darwin_amd64";
        "x86_64-linux" = "linux_amd64";
      };
    in
    platformMap.${terraformSystem};
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "terraform";
  version = terraformVersion;

  src = pkgs.fetchzip {
    url = "https://releases.hashicorp.com/terraform/${terraformVersion}/terraform_${terraformVersion}_${terraformPlatform}.zip";
    hash = terraformHashes.${terraformSystem};
    stripRoot = false;
  };

  sourceRoot = ".";

  installPhase = ''
    ${lib.getExe' pkgs.coreutils "install"} --directory "$out/bin"
    ${lib.getExe' pkgs.coreutils "install"} --mode 0755 "$src/terraform" "$out/bin/terraform"
  '';

  meta = {
    description = "Infrastructure as code tool from the official HashiCorp binary release.";
    homepage = "https://www.terraform.io/";
    license = lib.licenses.bsl11;
    mainProgram = "terraform";
    platforms = builtins.attrNames terraformHashes;
  };
}
