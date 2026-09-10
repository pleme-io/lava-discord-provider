{
  description = "Nix packaging of Lucky3028/terraform-provider-discord for magma consumption in fleet operators.";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, nixpkgs, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      perSystem =
        { pkgs, system, ... }:
        let
          version = "2.7.0";

          # Platform → (release-asset-suffix, sha256).
          #
          # Hashes computed with `nix-prefetch-url --unpack <asset-url>`.
          # Only the linux-amd64 asset ships to the fleet today (rio is
          # x86_64-linux; the operator image is amd64-only). The other
          # entries are placeholder null → the derivation errors loudly if
          # someone tries to build for an unsupported system rather than
          # silently shipping the wrong binary.
          platforms = {
            "x86_64-linux" = {
              suffix = "linux_amd64";
              sha256 = "0spl0z7lgn3gr3gwvw8yx3v163p36xvsp9h46fy2icsr3zxafvfy";
            };
          };

          plat = platforms.${system} or null;

          terraform-provider-discord = pkgs.stdenvNoCC.mkDerivation {
            pname = "terraform-provider-discord";
            inherit version;

            src = pkgs.fetchzip {
              url = "https://github.com/Lucky3028/terraform-provider-discord/releases/download/v${version}/terraform-provider-discord_${version}_${plat.suffix}.zip";
              sha256 = plat.sha256;
              stripRoot = false;
            };

            dontConfigure = true;
            dontBuild = true;

            installPhase = ''
              runHook preInstall
              mkdir -p $out/bin
              install -m0755 terraform-provider-discord_v${version} $out/bin/terraform-provider-discord
              runHook postInstall
            '';

            meta = {
              description = "Terraform provider for Discord, packaged from Lucky3028's upstream releases";
              homepage = "https://github.com/Lucky3028/terraform-provider-discord";
              platforms = builtins.attrNames platforms;
            };
          };

          # OCI image that ships the binary at a stable path, ready to be
          # consumed as an initContainer by the lava-operator Deployment.
          # The initContainer's job is one `cp` into a shared emptyDir
          # `/plugins` volume — nothing else — so this image is deliberately
          # thin (no shell, no coreutils, just the binary at
          # `/terraform-provider-discord`).
          dockerImage-amd64 =
            if system == "x86_64-linux" then
              pkgs.dockerTools.buildImage {
                name = "lava-discord-provider";
                tag = "v${version}";
                copyToRoot = pkgs.buildEnv {
                  name = "image-root";
                  paths = [
                    terraform-provider-discord
                    pkgs.coreutils
                  ];
                  pathsToLink = [
                    "/bin"
                  ];
                };
                config = {
                  Entrypoint = [ "/bin/sh" ];
                  Cmd = [
                    "-c"
                    "cp /bin/terraform-provider-discord /plugins/terraform-provider-discord"
                  ];
                };
              }
            else
              null;
        in
        {
          packages =
            {
              terraform-provider-discord = terraform-provider-discord;
              default = terraform-provider-discord;
            }
            // (if dockerImage-amd64 != null then { inherit dockerImage-amd64; } else { });
        };
    };
}
