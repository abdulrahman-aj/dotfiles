# TODO

- [ ] Use the Home Manager app list in `nixos/flake.nix` on Arch too, so both systems
  install the same apps. It installs and updates on Arch in a test home, but real use needs:
  - `scripts/setup-nixos.sh` to run on Arch. It exits unless `nixos-version` exists.
  - Graphics drivers for Nix apps: set `targets.genericLinux.enable`, then run the `sudo`
    command Home Manager prints, again whenever it warns. This is untested. NVIDIA's own
    driver must match Arch's version exactly. See
    [Home Manager's GPU guide](https://github.com/nix-community/home-manager/blob/master/docs/manual/usage/gpu-non-nixos.md).
  - The same apps removed from `scripts/setup-arch.sh`, or each is installed twice. Pacman
    keeps the system: kernel, drivers, desktop and Tailscale.
