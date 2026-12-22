# Personal tools for a NixOS desktop, loaded with the name of the user who may
# run `tailscale` without sudo. See "NixOS" in the README.
{ user }:
{ pkgs, ... }:
let
  # Upstream's AppImage, because nixpkgs is several releases behind. To update,
  # copy the version and sha512 from the new release's latest-linux.yml.
  t3code = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "t3code";
    version = "0.1.17";
    src = pkgs.appimageTools.extract {
      inherit (finalAttrs) pname version;
      src = pkgs.fetchurl {
        url = "https://github.com/pingdotgg/t3code/releases/download/v${finalAttrs.version}/T3-Code-x86_64.AppImage";
        hash = "sha512-ugcb7bElWTodX7P4s4elkIsWCQxPMyyjywhSlPjKJKv9YSUqpPTWBIx4PWNJLNqzcad6Jl21/kGPfzTyQKABQQ==";
      };
    };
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
      rm -r $out/lib/{usr,AppRun,.DirIcon,t3code.png}
      ln -s $out/lib/t3code $out/bin/t3code
      substitute t3code.desktop $out/share/applications/t3code.desktop --replace-fail Exec=AppRun Exec=t3code
    '';
  });
in
{
  environment.systemPackages = [ t3code ] ++ (with pkgs; [
    stow # `make` deploys the dotfiles with it
    zed-editor starship zoxide eza fzf fd bat jq
    lazygit delta tealdeer worktrunk
    desktop-file-utils # T3 Code registers its links with update-desktop-database
  ]);

  # Bash stays the login shell; ~/.bashrc starts fish in terminals.
  programs.fish.enable = true;

  services.tailscale = { enable = true; extraSetFlags = [ "--operator=${user}" ]; };
}
