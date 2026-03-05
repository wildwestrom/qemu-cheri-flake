{
  description = "Nix packaging for CTSRD-CHERI QEMU, including a riscv64-purecap-focused package";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = lib.genAttrs systems;

      overlay = final: prev: {
        qemu-cheri = final.callPackage ./pkgs/qemu-cheri/default.nix { };
        qemu-cheri-riscv64-purecap = final.callPackage ./pkgs/qemu-cheri/default.nix {
          targetList = [
            "riscv64-softmmu"
            "riscv64cheri-softmmu"
          ];
          ensureRiscv64Purecap = true;
        };
      };
    in
    {
      overlays.default = overlay;

      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ overlay ];
          };
        in
        {
          default = pkgs.qemu-cheri-riscv64-purecap;
          qemu-cheri = pkgs.qemu-cheri;
          qemu-cheri-riscv64-purecap = pkgs.qemu-cheri-riscv64-purecap;
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.qemu-cheri-riscv64-purecap}/bin/qemu-system-riscv64-purecap";
        };
        qemu-system-riscv64-purecap = {
          type = "app";
          program = "${self.packages.${system}.qemu-cheri-riscv64-purecap}/bin/qemu-system-riscv64-purecap";
        };
      });
    };
}
