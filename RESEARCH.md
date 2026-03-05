# QEMU-CHERI Build + Nix Packaging Notes

## What the references tell us

- `CTSRD-CHERI/qemu` is the QEMU fork to build for CHERI and is the one `cheribuild.py qemu` uses.
- The CHERI workflow expects QEMU binaries in an SDK-style location, but there is nothing special about the install mechanism beyond normal `configure && make && make install`.
- Linux build prerequisites called out by the CHERI docs overlap strongly with nixpkgs' QEMU dependencies: `glib`, `pixman`, `bison`, `flex`, `pkg-config`, `libcap-ng`, `attr`, `libaio`, etc.
- Nixpkgs' current QEMU expression shows important packaging details we should preserve:
  - use QEMU's custom `configure` flow (not Meson's default configure phase),
  - patch shebangs and avoid `VERSION` filename collisions in Nix builds,
  - optional `--target-list=...` to control build scope.

## Recommended packaging approach

1. Start from nixpkgs `pkgs/applications/virtualization/qemu/default.nix`.
1. Swap `src` to `CTSRD-CHERI/qemu`.
1. Keep a minimal, headless feature set first (no GTK/SDL/SPICE) to reduce closure and failure surface.
1. Keep `targetList` configurable, defaulting to `null` so the fork controls targets unless we explicitly pin them.
1. Only add extra CHERI-specific flags if required by the fork at the pinned commit.

## Artifacts added in this repo

- `pkgs/qemu-cheri/default.nix`: first-pass derivation intended for iterative hardening.
- `default.nix`: convenience entrypoint to call the package from `<nixpkgs>`.

## How to use

Build:

```bash
nix-build
```

Build with explicit targets:

```bash
nix-build --arg targetList '[ "riscv64-softmmu" "mips64-softmmu" ]'
```

Run a quick smoke check:

```bash
./result/bin/qemu-system-riscv64 --version
```

## Pinning source

The derivation currently uses placeholder `rev` and `hash` values. Replace them with a real CHERI QEMU commit and SRI hash:

```bash
nix-prefetch-git https://github.com/CTSRD-CHERI/qemu.git --rev <commit>
```

Then copy `rev` and the resulting `hash` into `pkgs/qemu-cheri/default.nix`.

## Expected iteration points

- If configure fails with unknown targets, query target names from that specific source revision and set `targetList` accordingly.
- If docs/tests pull in more python tooling, either disable docs/tests (current default) or add missing python deps following the nixpkgs pattern.
- If CHERI fork needs additional libs (for example `libslirp` toggles), keep them optional parameters and gate configure flags with `lib.optional`.
