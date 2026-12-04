{
  description = "ZMK firmware for the beekeeb Toucan2";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    zmk-nix = {
      url = "github:lilyinstarlight/zmk-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, zmk-nix }: let
    forAllSystems = nixpkgs.lib.genAttrs (nixpkgs.lib.attrNames zmk-nix.packages);
  in {
    packages = forAllSystems (system: let
      builders = zmk-nix.legacyPackages.${system};

      # Only files that affect the firmware, so editing e.g. the README or this
      # flake does not trigger a rebuild.
      src = nixpkgs.lib.sourceFilesBySuffices self [
        ".board" ".cmake" ".conf" ".defconfig" ".dts" ".dtsi" ".json" ".keymap"
        ".overlay" ".shield" ".yml" "_defconfig" ".c" ".h" "CMakeLists.txt"
      ];

      board = "seeeduino_xiao_ble";

      # Hash of everything `west update` fetches for config/west.yml.
      # After changing a revision there: set this to "", run `nix build`, and
      # paste in the hash from the mismatch error.
      zephyrDepsHash = "sha256-NTmxlYYnUQjwVXR49pAhEe3DX2fzl9X/ng3qnYNmSIo=";

      meta = {
        description = "ZMK firmware for the beekeeb Toucan2";
        license = nixpkgs.lib.licenses.mit;
        platforms = nixpkgs.lib.platforms.all;
      };

      # The nanopb bundled with ZMK v0.3 (used for ZMK Studio) imports
      # pkg_resources, which current setuptools no longer ships. Swap in an
      # equivalent lookup. Can go once ZMK is bumped to a newer nanopb.
      postConfigure = ''
        sed -i \
          -e 's/import pkg_resources/import grpc_tools/' \
          -e "s/pkg_resources.resource_filename('grpc_tools', '_proto')/os.path.join(os.path.dirname(grpc_tools.__file__), '_proto')/" \
          ../modules/lib/nanopb/generator/proto/{__init__,_utils}.py
      '';

      # The three builds mirror build.yaml. They are not exported on their own:
      # `nix build` always builds all of them.

      # Left half is the split central and carries ZMK Studio.
      left = builders.buildKeyboard {
        name = "toucan2-left";
        inherit src board zephyrDepsHash meta postConfigure;
        shield = "toucan_left rgbled_adapter nice_view_gem";
        enableZmkStudio = true;
      };

      right = builders.buildKeyboard {
        name = "toucan2-right";
        inherit src board zephyrDepsHash meta;
        inherit (left) westDeps;
        shield = "toucan_right rgbled_adapter";
        # The trackpad driver needs tan(). The official Zephyr SDK provides it
        # via picolibc; the nixpkgs ARM toolchain only has Zephyr's minimal
        # libc (no libm) or newlib, so use newlib here.
        extraCmakeFlags = [ "-DCONFIG_NEWLIB_LIBC=y" ];
      };

      settings-reset = builders.buildKeyboard {
        name = "toucan2-settings-reset";
        inherit src board zephyrDepsHash meta;
        inherit (left) westDeps;
        shield = "settings_reset";
      };

      # result/{toucan_left,toucan_right,settings_reset}.uf2
      firmware = nixpkgs.legacyPackages.${system}.runCommand "toucan2-firmware" {
        inherit meta;
      } ''
        mkdir $out
        cp ${left}/zmk.uf2 $out/toucan_left.uf2
        cp ${right}/zmk.uf2 $out/toucan_right.uf2
        cp ${settings-reset}/zmk.uf2 $out/settings_reset.uf2
      '';
    in {
      default = firmware;
    });

    devShells = forAllSystems (system: {
      default = zmk-nix.devShells.${system}.default;
    });
  };
}
