# qemu-cheri-build

Nix packaging for [CTSRD-CHERI/qemu](https://github.com/CTSRD-CHERI/qemu), with a flake output focused on `riscv64-purecap`.

## Quick start

Build the default package (focused `riscv64-purecap` target set):

```bash
nix build .#default
```

Run the CHERI RISC-V system binary:

```bash
./result/bin/qemu-system-riscv64-purecap --version
```

Build the broader package:

```bash
nix build .#qemu-cheri
```

## Consume from another flake

```nix
{
  inputs.qemu-cheri.url = "github:<your-org>/qemu-cheri-build";

  outputs = { self, nixpkgs, qemu-cheri, ... }:
  let
    system = "x86_64-linux";
    pkgs = import nixpkgs {
      inherit system;
      overlays = [ qemu-cheri.overlays.default ];
    };
  in {
    packages.${system}.my-env = pkgs.mkShell {
      packages = [
        pkgs.qemu-cheri-riscv64-purecap
      ];
    };
  };
}
```

You can also reference the package directly without the overlay:

```nix
qemu-cheri.packages.${system}.qemu-cheri-riscv64-purecap
```

## Licensing

This repository's own source files (Nix expressions, docs, and glue code) are licensed under MIT; see `LICENSE`.

The packaged upstream software is [CTSRD-CHERI/qemu](https://github.com/CTSRD-CHERI/qemu), which is GPL-2.0-or-later. The derivation metadata reflects this via `meta.license = lib.licenses.gpl2Plus`.
