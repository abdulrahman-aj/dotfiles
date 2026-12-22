{
  description = "Personal apps for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    t3code = {
      url = "file+https://github.com/pingdotgg/t3code/releases/latest/download/T3-Code-x86_64.AppImage";
      flake = false;
    };
  };

  outputs = { nixpkgs, t3code, ... }:
    let pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in {
      packages.x86_64-linux.tools = pkgs.buildEnv {
        name = "tools";
        paths = with pkgs; [
          stow gh gnumake python3 nodejs mise
          fish neovim zed-editor starship zoxide eza fzf fd bat jq
          lazygit delta tealdeer worktrunk
          (writeShellScriptBin "zen-browser" ''exec flatpak run app.zen_browser.zen "$@"'')
          desktop-file-utils # T3 Code registers its links with update-desktop-database
        ];
      };

      # Upstream's AppImage, because nixpkgs lags behind. Patched instead of run in
      # appimageTools' sandbox, where sudo can't work in T3's terminals.
      packages.x86_64-linux.t3code = pkgs.stdenv.mkDerivation {
        name = "t3code";
        src = pkgs.appimageTools.extract { pname = "t3code"; version = "latest"; src = t3code; };
        nativeBuildInputs = with pkgs; [ autoPatchelfHook wrapGAppsHook3 ];
        buildInputs = with pkgs; [ alsa-lib cups gtk3 libgbm libsecret nspr nss systemdMinimal ];
        # Opened by name at run time, so autoPatchelf can't find them.
        runtimeDependencies = with pkgs; map lib.getLib [ libGL libnotify libpulseaudio libsecret libva pciutils pipewire ];
        autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ]; # unused musl builds of Node modules
        dontStrip = true;
        installPhase = ''
          mkdir -p $out/bin $out/share/applications
          cp -r . $out/lib
          test -s $out/lib/resources/app.asar # or an incomplete release would replace a working T3 Code
          mv $out/lib/usr/share/icons $out/share/
          rm -r $out/lib/{usr,.DirIcon,t3code.png} # AppImage plumbing, with old GTK libraries
          ln -s $out/lib/t3code $out/bin/t3code
          substitute t3code.desktop $out/share/applications/t3code.desktop --replace-fail Exec=AppRun Exec=t3code
        '';
      };
    };
}
