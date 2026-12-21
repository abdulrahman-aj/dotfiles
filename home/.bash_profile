# Arch's skeleton ships this file and NixOS doesn't. Without it, login shells,
# including the one that starts the desktop session, never read ~/.bashrc.
# shellcheck source=.bashrc
[[ -f ~/.bashrc ]] && . ~/.bashrc
