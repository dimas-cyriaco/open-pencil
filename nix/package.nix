{
  lib,
  stdenv,
  rustPlatform,
  bun,
  cargo-tauri,
  copyDesktopItems,
  glib-networking,
  libappindicator-gtk3,
  librsvg,
  makeBinaryWrapper,
  makeDesktopItem,
  nodejs,
  openssl,
  pkg-config,
  webkitgtk_4_1,
  wrapGAppsHook4,
  writableTmpDirAsHomeHook,
}:

rustPlatform.buildRustPackage (finalAttrs:
let
  packageJson = lib.importJSON ../package.json;
in
{
  pname = "open-pencil";
  version = packageJson.version;

  src = ../.;

  cargoRoot = "desktop";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoLock.lockFile = ../desktop/Cargo.lock;

  node_modules = stdenv.mkDerivation {
    pname = "${finalAttrs.pname}-node-modules";
    inherit (finalAttrs) src version;

    nativeBuildInputs = [
      bun
      writableTmpDirAsHomeHook
    ];

    dontConfigure = true;
    dontFixup = true;
    dontPatchShebangs = true;

    buildPhase = ''
      runHook preBuild

      export BUN_INSTALL_CACHE_DIR=$(mktemp -d)

      bun install \
        --frozen-lockfile \
        --ignore-scripts \
        --no-progress \
        --cpu="*" \
        --os="linux"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      find . -type d -name node_modules -exec cp -R --parents {} $out \;

      runHook postInstall
    '';

    outputHash = "sha256-QaKSf4f1G0eA5iCMp/Ynfge/4fpGnJIhnZsHCzCjyJ4=";
    outputHashMode = "recursive";
  };

  nativeBuildInputs = [
    bun
    cargo-tauri.hook
    copyDesktopItems
    makeBinaryWrapper
    nodejs
    pkg-config
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [ wrapGAppsHook4 ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    glib-networking
    libappindicator-gtk3
    librsvg
    openssl
    webkitgtk_4_1
  ];

  env = {
    CI = "true";
    TAURI_SKIP_SIDECAR_SIGNATURE_CHECK = "true";
  };

  postPatch = ''
    node <<'NODE'
    const fs = require('node:fs')
    const path = 'desktop/tauri.conf.json'
    const config = JSON.parse(fs.readFileSync(path, 'utf8'))

    if (config.bundle?.macOS?.info) {
      delete config.bundle.macOS.info
    }

    fs.writeFileSync(path, JSON.stringify(config, null, 2) + '\n')
    NODE
  '';

  configurePhase = ''
    runHook preConfigure

    cp -R ${finalAttrs.node_modules}/. .

    find . -type d -name node_modules -exec chmod -R u+rw {} +
    find . -type d -path '*/node_modules/.bin' -exec chmod -R u+x {} +
    patchShebangs node_modules packages/*/node_modules

    export HOME=$TMPDIR
    export PATH="$PWD/node_modules/.bin:$PATH"

    runHook postConfigure
  '';

  postInstall = ''
    if [ -x "$out/bin/OpenPencil" ] && [ ! -e "$out/bin/open-pencil" ]; then
      ln -s OpenPencil "$out/bin/open-pencil"
    fi

    if [ -x "$out/bin/open-pencil" ] && [ ! -e "$out/bin/openPencil" ]; then
      ln -s open-pencil "$out/bin/openPencil"
    fi

    install -Dm644 desktop/icons/128x128.png \
      "$out/share/icons/hicolor/128x128/apps/open-pencil.png"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "open-pencil";
      desktopName = "OpenPencil";
      exec = "open-pencil %U";
      icon = "open-pencil";
      categories = [
        "Graphics"
        "Office"
      ];
      startupWMClass = "OpenPencil";
      terminal = false;
    })
  ];

  doCheck = false;

  meta = {
    description = "Open-source design editor for .fig and .pen files";
    homepage = "https://github.com/open-pencil/open-pencil";
    license = lib.licenses.mit;
    mainProgram = "open-pencil";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
})
