{
  description = "Editor, shell and command-line tools for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in {
      packages.x86_64-linux.default = pkgs.buildEnv {
        name = "tools";
        paths = with pkgs; [
          stow gh gnumake python3 # deploying the dotfiles and agent-config needs these
          mise nodejs # nodejs also runs Codex and installs ccusage
          fish neovim zed-editor starship zoxide eza fzf fd bat jq
          lazygit delta tealdeer worktrunk
          desktop-file-utils # T3 Code registers its links with update-desktop-database
        ];
      };
    };
}
