# Lima and the orca-claude-vm credential proxy.
#
# The proxy holds Kyle's Claude and GitHub tokens, so it runs from a
# /nix/store copy pinned to `proxyRev`, never from the mutable checkout. A
# change to the proxy needs a new rev here, a rebuild and a switch.
{
  lib,
  pkgs,
  ...
}: let
  # Commit of github.com/klutchell/orca-claude-vm to run. The agent stays off
  # while this is null. Set it to a merged commit that has the Host allowlist.
  proxyRev = null;

  # fetchGit of the local checkout: the repo is private, and a local fetch
  # needs no GitHub credentials at eval time. The rev pins the content.
  src = builtins.fetchGit {
    url = "file:///Users/kyle/src/klutchell/orca-claude-vm";
    rev = proxyRev;
  };
in {
  environment.systemPackages = [pkgs.lima];

  # A user agent, not a daemon: only the GUI session can read the login Keychain.
  launchd.user.agents.orca-claude-vm-proxy = lib.mkIf (proxyRev != null) {
    serviceConfig = {
      Label = "local.orca-claude-vm.proxy";
      ProgramArguments = ["${pkgs.nodejs}/bin/node" "${src}/proxy/proxy.mjs"];
      RunAtLoad = true;
      KeepAlive = true;
      # The proxy runs /usr/bin/security to read the Keychain.
      EnvironmentVariables.PATH = "/usr/bin:/bin";
      StandardOutPath = "/Users/kyle/Library/Logs/orca-claude-vm-proxy.log";
      StandardErrorPath = "/Users/kyle/Library/Logs/orca-claude-vm-proxy.log";
    };
  };
}
