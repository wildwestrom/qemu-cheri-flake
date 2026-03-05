{
  lib,
  stdenv,
  fetchgit,
  pkg-config,
  python3,
  glib,
  pixman,
  zlib,
  curl,
  dtc,
  ninja,
  meson,
  perl,
  flex,
  bison,
  libslirp,
  samba ? null,
  libcap_ng ? null,
  libcap ? null,
  attr ? null,
  libaio ? null,
  targetList ? null, # null => cheribuild-compatible default list logic
  gui ? false,
  useSmbd ? false,
  ensureRiscv64Purecap ? true,
}:

let
  defaultCheriTargetList = [
    "arm-softmmu"
    "aarch64-softmmu"
    "morello-softmmu"
    "mips64-softmmu"
    "mips64cheri128-softmmu"
    "riscv64-softmmu"
    "riscv64cheri-softmmu"
    "riscv32-softmmu"
    "riscv32cheri-softmmu"
    "x86_64-softmmu"
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "qemu-cheri";
  version = "0f0babda7d12acacccc43cca341645dd8c47e693";

  src = fetchgit {
    url = "https://github.com/CTSRD-CHERI/qemu.git";
    rev = "0f0babda7d12acacccc43cca341645dd8c47e693";
    fetchSubmodules = true;
    hash = "sha256-pd3T7SvmCZM9zO1NAUcQTjAeoRHU4UsfUBNuJJzSON4=";
  };

  nativeBuildInputs = [
    pkg-config
    python3
    flex
    bison
    meson
    ninja
    perl
    dtc
  ];

  buildInputs = [
    glib
    zlib
    pixman
    curl
    libslirp
  ]
  ++ lib.optional (samba != null) samba
  ++ lib.optionals stdenv.hostPlatform.isLinux (
    builtins.filter (x: x != null) [
      libcap_ng
      libcap
      attr
      libaio
    ]
  );

  dontUseMesonConfigure = true;
  dontAddStaticConfigureFlags = true;
  enableParallelBuilding = true;

  preConfigure = ''
    unset CPP
    # Ensure patchShebangs rewrites this helper used by Meson custom commands.
    chmod +x ./scripts/shaderinclude.pl
    patchShebangs .

    # QEMU uses a top-level VERSION file; avoid include-path collisions.
    if [ -f VERSION ]; then
      mv VERSION QEMU_VERSION
      substituteInPlace configure \
        --replace-fail '$source_path/VERSION' '$source_path/QEMU_VERSION'
      if [ -f meson.build ]; then
        substituteInPlace meson.build \
          --replace-fail "'VERSION'" "'QEMU_VERSION'" || true
      fi
      if [ -f docs/conf.py ]; then
        substituteInPlace docs/conf.py \
          --replace-fail "'../VERSION'" "'../QEMU_VERSION'" || true
      fi
    fi
  '';

  configureFlags = [
    "--prefix=${placeholder "out"}"
    "--disable-strip"
    "--disable-xen"
    "--disable-docs"
    "--disable-rdma"
    "--disable-werror"
    "--disable-capstone"
    "--disable-bsd-user"
    "--disable-linux-user"
    "--disable-stack-protector"
    "--enable-slirp"
  ]
  ++ lib.optionals (!gui) [
    "--disable-sdl"
    "--disable-gtk"
    "--disable-opengl"
    "--disable-virglrenderer"
  ]
  ++ lib.optional (stdenv.hostPlatform.isDarwin && !gui) "--disable-cocoa"
  ++ lib.optional (useSmbd && samba != null) "--smbd=${samba}/bin/smbd";

  configurePhase = ''
    runHook preConfigure

    resolved_target_list="${
      if targetList == null then lib.concatStringsSep "," defaultCheriTargetList else lib.concatStringsSep "," targetList
    }"
    # Match cheribuild behavior: append std targets if present, and prefer xcheri names when available.
    if [ "${if targetList == null then "1" else "0"}" = "1" ] && [ -f configs/targets/riscv32cheristd-softmmu.mak ]; then
      case ",$resolved_target_list," in
        *,riscv32cheristd-softmmu,*) ;;
        *) resolved_target_list="$resolved_target_list,riscv32cheristd-softmmu" ;;
      esac
      case ",$resolved_target_list," in
        *,riscv64cheristd-softmmu,*) ;;
        *) resolved_target_list="$resolved_target_list,riscv64cheristd-softmmu" ;;
      esac
    fi
    if [ "${if targetList == null then "1" else "0"}" = "1" ] && [ -f configs/targets/riscv32xcheri-softmmu.mak ]; then
      resolved_target_list="''${resolved_target_list//riscv32cheri-softmmu/riscv32xcheri-softmmu}"
      resolved_target_list="''${resolved_target_list//riscv64cheri-softmmu/riscv64xcheri-softmmu}"
    fi

    echo "Using --target-list=$resolved_target_list"
    ./configure ${lib.escapeShellArgs finalAttrs.configureFlags} --target-list="$resolved_target_list"

    runHook postConfigure
  '';

  preBuild = "cd build";

  postInstall = ''
    # Convenience alias, same behavior as nixpkgs qemu package.
    if [ -x "$out/bin/qemu-system-${stdenv.hostPlatform.qemuArch}" ]; then
      ln -s "$out/bin/qemu-system-${stdenv.hostPlatform.qemuArch}" "$out/bin/qemu-kvm"
    fi

    # Stable entrypoint for CheriBSD riscv64-purecap workflows.
    cheri_riscv64_bin=""
    for candidate in \
      "$out/bin/qemu-system-riscv64xcheri" \
      "$out/bin/qemu-system-riscv64cheri" \
      "$out/bin/qemu-system-riscv64cheristd"
    do
      if [ -x "$candidate" ]; then
        cheri_riscv64_bin="$candidate"
        break
      fi
    done

    if [ -n "$cheri_riscv64_bin" ]; then
      ln -s "$cheri_riscv64_bin" "$out/bin/qemu-system-riscv64-purecap"
    elif [ "${if ensureRiscv64Purecap then "1" else "0"}" = "1" ]; then
      echo "error: no CHERI RISC-V QEMU binary was produced." >&2
      echo "error: expected one of qemu-system-riscv64{xcheri,cheri,cheristd}." >&2
      echo "error: ensure target-list includes a CHERI riscv64 softmmu target." >&2
      exit 1
    fi
  '';

  meta = with lib; {
    homepage = "https://github.com/CTSRD-CHERI/qemu";
    description = "QEMU fork with CHERI support";
    license = licenses.gpl2Plus;
    platforms = platforms.unix;
    mainProgram = "qemu-kvm";
  };

  passthru = {
    riscv64PurecapBinary = "bin/qemu-system-riscv64-purecap";
    riscv64PurecapCandidates = [
      "bin/qemu-system-riscv64xcheri"
      "bin/qemu-system-riscv64cheri"
      "bin/qemu-system-riscv64cheristd"
    ];
  };
})
