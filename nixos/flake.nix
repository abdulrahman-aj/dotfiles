{
  description = "Personal apps for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    zen.url = "github:0xc000022070/zen-browser-flake";
    zen.inputs.nixpkgs.follows = "nixpkgs";
    zen.inputs.home-manager.follows = "home-manager";
    t3code = {
      url = "file+https://github.com/pingdotgg/t3code/releases/latest/download/latest-linux.yml";
      flake = false;
    };
  };

  outputs = inputs:
    let
      pkgs = import inputs.nixpkgs { system = "x86_64-linux"; config.allowUnfree = true; };

      # Named as on Arch, for the shared shortcuts and default browser.
      zen = pkgs.symlinkJoin {
        name = "zen";
        paths = [ inputs.zen.packages.x86_64-linux.beta ]; # Zen's stable releases
        postBuild = ''
          ln -s zen-beta $out/bin/zen-browser
          mv $out/share/applications/{zen-beta,zen}.desktop
        '';
      };

      # Lock the update manifest so Nix can fetch the AppImage alongside the other apps.
      release = builtins.match "version: ([^\n]+)\n.*\npath: ([^\n]+)\nsha512: ([^\n]+)\n.*" (builtins.readFile inputs.t3code);
      version = builtins.elemAt release 0;
      appImage = pkgs.fetchurl {
        url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/${builtins.elemAt release 1}";
        hash = "sha512-${builtins.elemAt release 2}";
      };

      # Upstream's AppImage, because nixpkgs lags behind. Patched instead of run in
      # appimageTools' sandbox, where sudo can't work in T3's terminals.
      t3code = pkgs.stdenv.mkDerivation {
        name = "t3code";
        src = pkgs.appimageTools.extract { pname = "t3code"; inherit version; src = appImage; };
        nativeBuildInputs = with pkgs; [ autoPatchelfHook wrapGAppsHook3 ];
        buildInputs = with pkgs; [ alsa-lib cups gtk3 libgbm libsecret nspr nss systemdMinimal ];
        # Opened by name at run time, so autoPatchelf can't find them.
        runtimeDependencies = with pkgs; map lib.getLib [ libGL libnotify libpulseaudio libsecret libva pciutils pipewire ];
        autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ]; # unused musl builds of Node modules
        dontStrip = true;
        installPhase = ''
          mkdir -p $out/bin $out/share/applications
          cp -r . $out/lib
          mv $out/lib/usr/share/icons $out/share/
          rm -r $out/lib/{usr,.DirIcon,t3code.png} # AppImage plumbing, with old GTK libraries
          ln -s $out/lib/t3code $out/bin/t3code
          substitute t3code.desktop $out/share/applications/t3code.desktop --replace-fail Exec=AppRun Exec=t3code
        '';
      };
    in {
      # Installs only the packages below. Stow links the settings.
      homeConfigurations.default = inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ {
          # Read from the environment (--impure), so the repo names no user.
          home.username = builtins.getEnv "USER";
          home.homeDirectory = builtins.getEnv "HOME";
          home.stateVersion = "27.05";
          programs.home-manager.enable = true;
          news.display = "silent";
          home.packages = with pkgs; [
            t3code zen google-chrome zed-editor neovim
            herdr hunk fish starship zoxide eza fzf fd bat jq
            lazygit btop delta tealdeer worktrunk
            stow gh gnumake python3 nodejs mise
            desktop-file-utils # T3 Code registers its links with update-desktop-database
          ];
          # Keep the locked release metadata even after GitHub starts serving a newer release.
          home.extraDependencies = [ inputs.t3code ];
        } ];
      };
      packages.x86_64-linux = {
        inherit (pkgs) gh gnumake mise nodejs stow;
        inherit (inputs.home-manager.packages.x86_64-linux) home-manager;
      };
    };
}
