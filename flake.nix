{
  description = "Development shells for useless-lab";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      minimum = lib.trim (builtins.readFile ./.node-version);
    in {
      devShells = lib.genAttrs systems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          node = pkgs."nodejs_${lib.versions.major minimum}";
          jar = pkgs.fetchurl {
            url = "https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar";
            sha256 = builtins.head (lib.splitString " " (builtins.readFile ./tools/tla2tools.sha256));
          };
          tlc = pkgs.writeShellScriptBin "tlc" ''
            exec ${pkgs.jdk21}/bin/java -jar ${jar} "$@"
          '';
          common = [
            node pkgs.git pkgs.cacert pkgs.curl pkgs.elan pkgs.jdk21 tlc
          ];
        in
        assert lib.assertMsg (lib.versionAtLeast node.version minimum)
          "Node.js ${node.version} is older than ${minimum}. Update flake.lock.";
        {
          default = pkgs.mkShell { packages = common; };
        } // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          fhs = (pkgs.buildFHSEnv {
            name = "useless-lab-fhs";
            targetPkgs = p: common ++ (with p; [
              # Native executables installed by npm
              stdenv.cc.cc.lib zlib openssl gmp ncurses libffi
              # Playwright Chromium
              glib nss nspr atk at-spi2-core cups dbus libdrm mesa libgbm udev
              alsa-lib cairo pango expat libxkbcommon libxcb libx11
              libxcomposite libxdamage libxext libxfixes libxrandr
              libxshmfence gtk3 fontconfig freetype
            ]);
            runScript = "bash";
          }).env;
        });
    };
}
