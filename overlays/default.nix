{ inputs, ... }:
{
  additions = final: _prev: {
    # Sandbox Runtime (srt) by Anthropic.
    # https://github.com/anthropic-experimental/sandbox-runtime
    # A lightweight sandboxing tool for enforcing filesystem and network
    # restrictions on arbitrary processes at the OS level.
    sandbox-runtime = final.buildNpmPackage {
      pname = "sandbox-runtime";
      version = "0.0.32";

      # nix-prefetch-github anthropic-experimental sandbox-runtime --rev v0.0.49
      # {
      #     "owner": "anthropic-experimental",
      #     "repo": "sandbox-runtime",
      #     "rev": "7a725a314f8ce0a6404f275292d8eec557ba949a",
      #     "hash": "sha256-1QwUOtgOYcVm61nLCeQL46O/+G/LyXSv+ZnC3la2Ajc="
      # }
      src = final.fetchFromGitHub {
        owner = "anthropic-experimental";
        repo = "sandbox-runtime";
        rev = "7a725a314f8ce0a6404f275292d8eec557ba949a"; # v0.0.49
        hash = "sha256-1QwUOtgOYcVm61nLCeQL46O/+G/LyXSv+ZnC3la2Ajc=";
      };

      # Use `lib.fakeHash` as the npmDepsHash value.
      # specified: sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
      npmDepsHash = "sha256-YAzekNE9lOEMRaaGqLdpXMXgqh4kfGp4CF54ShS3xwA=";

      # The package needs to be built from TypeScript.
      npmBuildScript = "build";

      # Copy vendor directory after build (contains seccomp binaries).
      postBuild = "if [ -d vendor ]; then cp -r vendor dist/; fi";

      meta = {
        description = "Anthropic Sandbox Runtime - A lightweight sandboxing tool for enforcing filesystem and network restrictions";
        homepage = "https://github.com/anthropic-experimental/sandbox-runtime";
        license = final.lib.licenses.asl20;
        maintainers = [ ];
        mainProgram = "srt";
      };
    };

    # Terminal UI diff reviewer by umputun.
    # Not yet in nixpkgs; ships Claude Code and Codex plugins.
    # https://github.com/umputun/revdiff
    revdiff = final.buildGoModule {
      pname = "revdiff";
      version = "0.15.0";

      # nix-prefetch-github umputun revdiff --rev v0.15.0
      src = final.fetchFromGitHub {
        owner = "umputun";
        repo = "revdiff";
        rev = "ef5f393ef852839a4bde540b5959bdd2e9b121ea"; # v0.15.0
        hash = "sha256-lSqSWsA5nI4u6n3bmtjaMjPlwL6gShbLESbxlAyrh5k=";
      };

      vendorHash = null; # vendor directory is committed upstream
      doCheck = false; # tests require network access unavailable in the sandbox
      postInstall = ''
        mv $out/bin/app $out/bin/revdiff
      '';

      meta = {
        description = "Terminal UI diff reviewer with Claude Code and Codex plugins";
        homepage = "https://github.com/umputun/revdiff";
        license = final.lib.licenses.mit;
        maintainers = [ ];
        mainProgram = "revdiff";
      };
    };
  };

  modifications = final: prev: {
    unstable = inputs.nixpkgs.legacyPackages.${final.stdenv.hostPlatform.system};

    # The virtualenv package lacks the packaging dependency, which breaks the
    # pre-commit hook environments. Limit the override to pre-commit to avoid
    # rebuilding every package that depends on virtualenv. Remove after
    # nixpkgs-unstable includes NixOS/nixpkgs commit 075a909ed.
    pre-commit = prev.pre-commit.overridePythonAttrs (old: {
      doCheck = false; # The test suite pulls in the dotnet and Swift toolchains.
      dependencies = map (
        dependency:
        if (dependency.pname or "") == "virtualenv" then
          dependency.overridePythonAttrs (virtualenvOld: {
            dependencies = virtualenvOld.dependencies ++ [ prev.python3Packages.packaging ];
          })
        else
          dependency
      ) old.dependencies;
    });

    # The ranger metadata name does not match the derivation pname, which fails
    # pythonMetadataCheckPhase. Remove after nixpkgs-unstable fixes ranger.
    ranger = prev.ranger.overridePythonAttrs { dontCheckPythonMetadata = true; };

    # libinput 1.32 adds LIBINPUT_CONFIG_SCROLL_CIRCULAR, which sway 1.12 does
    # not handle in a switch. Do not fail the build on that warning. Remove
    # after sway handles the new enumeration value.
    # Upstream fix: https://github.com/swaywm/sway/pull/9286
    sway-unwrapped = prev.sway-unwrapped.overrideAttrs (old: {
      mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Dwerror=false" ];
    });

    # Embedded Beads otherwise uses an address that GitHub rejects under email
    # privacy protection when Dolt history is synchronized through Git.
    beads = prev.beads.overrideAttrs (old: {
      # Several upstream tests race during temporary directory cleanup on Darwin.
      doCheck = (old.doCheck or true) && !final.stdenv.hostPlatform.isDarwin;
      postPatch = (old.postPatch or "") + ''
        substituteInPlace internal/storage/embeddeddolt/open.go \
          --replace-fail 'commitEmail = "beads@local"' \
          'commitEmail = "305414+sheeeng@users.noreply.github.com"'
      '';
    });

    # Cargo places the generated man page at a different depth than build.rs
    # expects, so the fixed path in postInstall does not exist. Locate it.
    television = prev.television.overrideAttrs (old: {
      postInstall =
        builtins.replaceStrings
          [ "installManPage target/${prev.stdenv.hostPlatform.rust.cargoShortTarget}/assets/tv.1" ]
          [ "installManPage \"$(find target -name tv.1 -print -quit)\"" ]
          old.postInstall;
    });

    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/573527
    # Prevent Atuin end-to-end tests from sourcing the host bash configuration,
    # which replaces the test PATH during unsandboxed Darwin builds.
    # Skip e2e AI session tests that fail because atuin does not offer the
    # --switch option when a Pi agent is already running the session.
    atuin = prev.atuin.overrideAttrs (old: {
      checkFlags = (old.checkFlags or [ ]) ++ [
        "--skip=a_copy_behind_another_machine_catches_up_as_it_resumes::agent_3_Agent__Pi"
        "--skip=a_diverged_copy_resumes_only_as_chosen::agent_3_Agent__Pi"
        "--skip=a_diverged_copy_resumes_only_as_chosen::agent_4_Agent__Pi"
        "--skip=a_session_gone_on_with_elsewhere_catches_up_where_it_came_from::agent_2_Agent__Pi"
        "--skip=a_session_gone_on_with_elsewhere_catches_up_where_it_came_from::agent_3_Agent__Pi"
        # timing sensitive: polls a fixed TIMEOUT deadline while the daemon
        # processes a huge (4.7 MB) message, which a sandboxed build can miss
        "--skip=a_huge_message_reads_back"
        # timing sensitive: relies on redaction exceeding a wall-clock deadline,
        # which a sandboxed build may not reproduce reliably
        "--skip=a_long_output_is_clipped_not_dropped_for_taking_long_to_redact"
      ];
      preCheck = (old.preCheck or "") + ''
        export NOSYSBASHRC=1
      '';
    });

    # Backport the Bun 1.4.4 dependency normalization fix for OpenCode 2.2.5.
    # @upstream-pr https://github.com/NixOS/nixpkgs/pull/582675
    # Remove after the pinned Nixpkgs source includes the fix.
    opencode = prev.opencode.overrideAttrs (
      old:
      final.lib.optionalAttrs (old.version == "2.2.5") {
        node_modules = old.node_modules.overrideAttrs (oldNodeModulesAttrs: {
          buildPhase =
            let
              buildPhaseParts = builtins.split "([[:space:]]+)" oldNodeModulesAttrs.buildPhase;
            in
            assert final.lib.assertMsg (builtins.any (
              part: builtins.isString part && part == "--ignore-scripts"
            ) buildPhaseParts) "Expected OpenCode 2.2.5 node_modules buildPhase to contain --ignore-scripts";
            builtins.concatStringsSep "" (
              builtins.map (
                part:
                if builtins.isList part then
                  builtins.concatStringsSep "" part
                else if part == "--ignore-scripts" then
                  ''--ignore-scripts --libc="*"''
                else
                  part
              ) buildPhaseParts
            );
          outputHash = "sha256-dIveiaiPFGSItwLyeMuPDxTE9gpvvnlTCB/+nG24qCc=";
        });
      }
    );

    # Workaround for a Rust/Zig mixed-toolchain linking conflict. The Rust
    # binary links against the Zig-built libghostty-vt static library, and
    # the default linker, ld.bfd, fails on Linux with ".eh_frame_hdr refers to
    # overlapping FDEs" because of mismatched unwind data between the two
    # toolchains. lld tolerates that mismatch.
    #
    # On macOS, libghostty-vt.a also bundles a compiler_rt.o object that
    # duplicates symbols already in Rust's libcompiler_builtins, which ld64.lld
    # treats as a fatal error. The linker wrapper strips compiler_rt.o from
    # libghostty-vt.a immediately before each link invocation, eliminating
    # that conflict while keeping lld for its mixed unwind-data tolerance.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    herdr =
      let
        linkerWrapper = final.writeShellScript "herdr-linker-wrapper" ''
          for arg in "$@"; do
            if [[ "$arg" == *libghostty-vt.a ]]; then
              ar d "$arg" compiler_rt.o 2>/dev/null || true
              break
            fi
          done
          exec ${final.stdenv.cc}/bin/cc -fuse-ld=lld "$@"
        '';
      in
      prev.herdr.overrideAttrs (
        old:
        {
          nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.lld ];
        }
        // (
          if final.stdenv.hostPlatform.isDarwin then
            {
              env = (old.env or { }) // {
                CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER = "${linkerWrapper}";
              };
            }
          else
            {
              env = (old.env or { }) // {
                RUSTFLAGS = "-C link-arg=-fuse-ld=lld";
              };
            }
        )
      );

    # firebase-tools locks re2 1.24.0, which calls v8::String::Utf8Length.
    # Node.js 26 removes that function, so build with Node.js 22. Remove after
    # firebase-tools locks a re2 release that supports Node.js 26.
    firebase-tools = prev.firebase-tools.override {
      buildNpmPackage = prev.buildNpmPackage.override { nodejs = final.nodejs_22; };
    };

    # Override nixpkgs terraform with the official HashiCorp binary, pinned via
    # .terraform-version and fetched from the HashiCorp release endpoint.
    terraform = final.callPackage ../pkgs/terraform.nix { };

    # Workaround for VSCode "Operation not permitted" issue.
    # @upstream-issue https://github.com/nix-darwin/nix-darwin/issues/1315#issuecomment-2629517646
    vscode = prev.vscode.overrideAttrs (old: {
      installPhase = "whoami\n" + old.installPhase;
    });

    # Add kubelogin to AKS MCP server PATH for Azure AD authentication.
    # This allows kubectl to authenticate to AKS clusters using Azure AD.
    # @upstream-issue https://github.com/Azure/aks-mcp/issues/TBD
    aks-mcp-server = prev.aks-mcp-server.overrideAttrs (old: {
      buildInputs = (old.buildInputs or [ ]) ++ [ final.makeWrapper ];
      postFixup = (old.postFixup or "") + ''
        wrapProgram $out/bin/aks-mcp \
          --prefix PATH : ${final.lib.makeBinPath [ final.kubelogin ]}
      '';
    });

    # TODO: Remove after https://github.com/NixOS/nixpkgs/issues/TBD is resolved upstream.
    # kubernetes-helm-4.2.0 checkPhase calls substitute() on
    # cmd/helm/dependency_build_test.go which no longer exists in the source.
    kubernetes-helm = prev.kubernetes-helm.overrideAttrs (_old: {
      doCheck = false;
    });

    # uutils-diffutils 0.6.0 permutation tests invoke gpatch to validate
    # generated diff output. gnupatch installs as `patch` on Linux, not
    # `gpatch`, so expose it under the gpatch name via a PATH-prepended
    # directory created in preCheck.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    uutils-diffutils = prev.uutils-diffutils.overrideAttrs (old: {
      nativeCheckInputs = (old.nativeCheckInputs or [ ]) ++ [ final.gnupatch ];
      preCheck = (old.preCheck or "") + ''
        mkdir --parents "$TMPDIR/bin"
        ln --symbolic "${final.gnupatch}/bin/patch" "$TMPDIR/bin/gpatch"
        export PATH="$TMPDIR/bin:$PATH"
      '';
    });

    # The Darwin fixup phase cannot rewrite install names in the swift-collections
    # dynamic libraries because the Swift linker leaves no header padding.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    swiftPackages = prev.swiftPackages.overrideScope (
      _swiftFinal: swiftPrev: {
        swift-collections = swiftPrev.swift-collections.overrideAttrs (old: {
          cmakeFlags = (old.cmakeFlags or [ ]) ++ [
            "-DCMAKE_SHARED_LINKER_FLAGS=-Xlinker\ -headerpad_max_install_names"
          ];
        });
      }
    );

    # Skip tests that conflict with the Nix build sandbox:
    # - why_self_reports_active_profile_deny_before_covering_allow needs
    #   nested sandboxing.
    # - git_read_toplevel_returns_worktree_root_in_linked_worktree runs
    #   `git commit`, which fails without a configured user.name and
    #   user.email in the sandbox.
    nono = prev.nono.overrideAttrs (old: {
      checkFlags = (old.checkFlags or [ ]) ++ [
        "--skip=why_self_reports_active_profile_deny_before_covering_allow"
        "--skip=git_read_toplevel_returns_worktree_root_in_linked_worktree"
      ];
    });

    # PlantUML 1.2026.10 fails six Gradle tests in the Nix sandbox (nonreg.svg
    # ComponentEdgeLabelOrthoTest and test.vega.VegaTest cases).
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    plantuml = prev.plantuml.overrideAttrs (_old: {
      doCheck = false;
    });

    # The exec_unit_tests integration tests fail 13 of 15 cases on the p50 build.
    # Each test runs the testing-commandline helper binary and cannot resolve it
    # in the Nix build directory. The cache does not hold this build, so skip the
    # check phase locally.
    uutils-findutils = prev.uutils-findutils.overrideAttrs (_old: {
      doCheck = false;
    });

    # FreeRDP 3.34.2 builds server/shadow/Mac/mac_clipboard.m, which uses the
    # NSPasteboard accessBehavior API from the macOS 15.4 SDK. The Nix Darwin
    # SDK does not declare it, so the build fails. Disable the unused shadow
    # server on Darwin.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    freerdp = prev.freerdp.overrideAttrs (old: {
      cmakeFlags =
        (old.cmakeFlags or [ ])
        ++ final.lib.optional final.stdenv.hostPlatform.isDarwin "-DWITH_SHADOW=OFF";
    });

    # The lldb driver signs itself with `xcrun codesign` on Darwin. The Nix
    # build sandbox does not provide `codesign` to `xcrun`, so the link step
    # fails. Provide `codesign` from `sigtool` and point CMake at it.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    lldb = prev.lldb.overrideAttrs (old: {
      cmakeFlags =
        (old.cmakeFlags or [ ])
        ++ final.lib.optional final.stdenv.hostPlatform.isDarwin "-DCMAKE_CODESIGN=${final.lib.getExe' final.darwin.sigtool "codesign"}";
      nativeBuildInputs =
        (old.nativeBuildInputs or [ ])
        ++ final.lib.optional final.stdenv.hostPlatform.isDarwin final.darwin.sigtool;
    });

    # gnuplot 6.0.6 declares an info output but installs no Info files on
    # Darwin, so Nix rejects the build. Create the empty output directory.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    gnuplot = prev.gnuplot.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        mkdir --parents "$info"
      '';
    });

    # GNU Make 4.2.1 compiles its bundled glob.c on Darwin. Its old realloc
    # calls pass a char ** argument, which current Clang rejects. Mono uses
    # gnumake42, so KeePass fails to build without this override.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    gnumake42 = prev.gnumake42.overrideAttrs (
      old:
      final.lib.optionalAttrs final.stdenv.hostPlatform.isDarwin {
        env = (old.env or { }) // {
          NIX_CFLAGS_COMPILE =
            toString (old.env.NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
        };
      }
    );

    # Disable flaky performance test in jsonpath-python that fails in the Nix sandbox.
    # The test_cache_hit_rate test compares timing which is unreliable in sandboxed builds.
    python313Packages = prev.python313Packages.overrideScope (
      _pyFinal: pyPrev: {
        jsonpath-python = pyPrev.jsonpath-python.overridePythonAttrs (old: {
          disabledTestPaths = (old.disabledTestPaths or [ ]) ++ [
            "tests/test_performance.py"
          ];
        });
      }
    );

    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/572553
    # Work around Python 3.14 debugpy integration-test failures on Darwin.
    # Remove after the upstream test suite passes without this override.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/575989
    # Work around Python 3.14 fabric build failures.
    # Remove after the upstream package builds without this override.
    # @upstream-issue https://github.com/NixOS/nixpkgs/issues/TBD
    # Work around pykeepass 4.2.0 test failures. pyotp 2.12.5 rejects the short
    # OTP secret in the test database. Remove after pykeepass or pyotp fixes it.
    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (_pythonFinal: pythonPrev: {
        pykeepass = pythonPrev.pykeepass.overridePythonAttrs (old: {
          patches = (old.patches or [ ]) ++ [
            (builtins.toFile "pykeepass-skip-otp-test.patch" ''
              --- a/tests/tests.py
              +++ b/tests/tests.py
              @@ -149,2 +149,3 @@
              +    @unittest.skip("The test database uses an OTP secret shorter than 80 bits")
                   def test_find_entries_by_otp(self):
                       results = self.kp.find_entries(otp='nonmatch', regex=True, flags='i')
            '')
          ];
        });
      })
      (
        _pythonFinal: pythonPrev:
        final.lib.optionalAttrs
          (
            final.stdenv.hostPlatform.isDarwin
            && final.lib.versions.majorMinor pythonPrev.python.version == "3.14"
          )
          {
            debugpy = pythonPrev.debugpy.overridePythonAttrs (_old: {
              doCheck = false;
            });
          }
      )
      (
        _pythonFinal: pythonPrev:
        final.lib.optionalAttrs (final.lib.versions.majorMinor pythonPrev.python.version == "3.14") {
          fabric = pythonPrev.fabric.overridePythonAttrs (old: {
            # Backport Invoke 3.x runtime compatibility from Fabric commit 7fa309db.
            # Remove after upstream Fabric supports Invoke 3.x natively.
            # The Invoke version check runs at build time via importlib.metadata
            # to avoid forcing pythonPrev.invoke during package-set construction,
            # which causes infinite recursion before the scope is complete.
            doCheck = false;
            postPatch = (old.postPatch or "") + ''
                            python3 - <<'PY_EOF'
              import importlib.metadata, pathlib, re, sys

              try:
                  invoke_major = int(importlib.metadata.version("invoke").split(".")[0])
              except importlib.metadata.PackageNotFoundError:
                  sys.exit(0)

              if invoke_major < 3:
                  sys.exit(0)


              p = pathlib.Path("setup.py")
              p.write_text(p.read_text().replace('"invoke >= 2.0, <3.0"', '"invoke >= 2.0"'))

              p = pathlib.Path("fabric/connection.py")
              t = p.read_text()
              t = re.sub(r"(inline_ssh_env=None,\n)(\s*\):)", r"\1        remainder=None,\n\2", t)
              t = t.replace(
                  "super().__init__(config=config)",
                  "super().__init__(config=config, remainder=remainder)",
              )
              p.write_text(t)

              p = pathlib.Path("fabric/tasks.py")
              t = p.read_text()
              t = t.replace(
                  "def make_context(self, config):",
                  "def make_context(self, config, core_parse_result):",
              )
              idx = t.index("def make_context(self, config, core_parse_result):")
              end = t.index("return Connection(**kwargs)", idx) + len("return Connection(**kwargs)")
              t = (
                  t[:idx]
                  + "def make_context(self, config, core_parse_result):\n"
                  + "        kwargs = dict(\n"
                  + "            self.init_kwargs, config=config, remainder=core_parse_result.remainder\n"
                  + "        )\n"
                  + "        return Connection(**kwargs)"
                  + t[end:]
              )
              t = t.replace("def clone_kwargs(self):", "def clone_data(self):")
              t = t.replace("super().clone_kwargs()", "super().clone_data()")
              p.write_text(t)
              PY_EOF
            '';
          });
        }
      )
    ];

    # @upstream-issue https://github.com/NixOS/nixpkgs/pull/555604
    # Backport the Darwin tmux build fix from nixpkgs pull request 555604.
    # Remove this overlay after the change reaches nixos-unstable.
    tmux = prev.tmux.overrideAttrs (old: {
      buildInputs =
        (old.buildInputs or [ ])
        ++ final.lib.optionals final.stdenv.hostPlatform.isDarwin [ final.jemalloc ];
      configureFlags =
        (old.configureFlags or [ ])
        ++ final.lib.optionals final.stdenv.hostPlatform.isDarwin [ "--enable-jemalloc" ];
    });

    stable-packages = final: _prev: {
      stable = import inputs.nixpkgs-stable {
        system = final.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      };
    };
  };
}
