{
  description = "T3 Code's newest stable release, from upstream's AppImage because nixpkgs lags behind";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    appimage = {
      url = "file+https://github.com/pingdotgg/t3code/releases/latest/download/T3-Code-x86_64.AppImage";
      flake = false;
    };
  };

  outputs = { nixpkgs, appimage, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      inherit (pkgs) lib;
      contents = pkgs.appimageTools.extract {
        pname = "t3code";
        version = "latest";
        src = appimage;
        # Stop here, with a clear message, when a release no longer looks as expected.
        postExtract = ''
          for path in t3code t3code.desktop resources/app.asar usr/share/icons; do
            [ -e "$out/$path" ] || { echo "T3 Code's AppImage no longer contains $path: update nixos/t3code/flake.nix"; exit 1; }
          done
        '';
      };
    in {
      packages.x86_64-linux.default = pkgs.stdenv.mkDerivation {
        pname = "t3code";
        version = builtins.head (builtins.match ".*X-AppImage-Version=([^\n]+).*" (builtins.readFile "${contents}/t3code.desktop"));
        src = contents;
        # Patched rather than wrapped in appimageTools' sandbox, where sudo can't
        # work, so neither T3's terminals nor its agents could rebuild the system.
        nativeBuildInputs = with pkgs; [ autoPatchelfHook wrapGAppsHook3 ];
        buildInputs = with pkgs; [
          alsa-lib at-spi2-core cairo cups dbus expat glib gtk3 libgbm libsecret libxkbcommon nspr nss pango
          libx11 libxcb libxcomposite libxdamage libxext libxfixes libxrandr stdenv.cc.cc.lib systemdMinimal
        ];
        # Opened by name at run time, so autoPatchelf can't find them.
        runtimeDependencies = with pkgs; map lib.getLib [ libGL libnotify libpulseaudio libsecret libva pciutils pipewire ];
        autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ]; # unused musl builds of Node modules
        dontStrip = true;
        installPhase = ''
          mkdir -p $out/bin $out/share/applications
          cp -r . $out/lib
          mv $out/lib/usr/share/icons $out/share/
          # The rest is AppImage plumbing, with its own copies of old GTK libraries.
          rm -rf $out/lib/{usr,AppRun,.DirIcon,t3code.png}
          ln -s $out/lib/t3code $out/bin/t3code
          substitute t3code.desktop $out/share/applications/t3code.desktop --replace-fail Exec=AppRun Exec=t3code
        '';
      };
    };
}
