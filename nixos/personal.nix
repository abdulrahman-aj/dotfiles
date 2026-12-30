{
  # Let concurrent downloads from the binary cache use separate connections.
  nix.settings.http2 = false;
}
