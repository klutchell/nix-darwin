{
  config,
  pkgs,
  ...
}: let
  # Socket of the nix ssh-agent below. Apple's agent (the global SSH_AUTH_SOCK)
  # cannot hold an ed25519-sk key, so github.com and the misc-box forward use
  # this agent by path. A full path, because launchd does not expand `~`.
  sshAgentSocket = "${config.home.homeDirectory}/.ssh/agent.sock";

  # Local (this Mac) gpg-agent "extra" socket. This is the *restricted* socket:
  # it permits normal sign/decrypt but refuses key-management operations, which
  # makes it the safe one to forward. From `gpgconf --list-dir agent-extra-socket`.
  localGpgExtraSocket = "/Users/kyle/.gnupg/S.gpg-agent.extra";

  # A balena dev box reachable as `ssh misc<N>`, with the local nix ssh-agent
  # and the GPG agent forwarded so the remote can auth and sign (both via the
  # YubiKey) as if it were this machine. Each use of the forwarded ssh-agent
  # asks for a touch on the YubiKey, so root on the remote cannot use the key
  # silently.
  #
  # `remoteGpgSocket` is the remote's own gpg-agent socket path. On systemd
  # Linux it is /run/user/<UID>/gnupg/S.gpg-agent -- confirm the UID per host
  # with `ssh misc<N> id -u`. The RemoteForward replaces that socket with a
  # tunnel back to our local extra socket.
  #
  # Remote-side requirements (cannot be set from this repo):
  #   * sshd_config: `StreamLocalBindUnlink yes` so the forwarded socket
  #     replaces any stale one (otherwise the forward silently fails).
  #   * import the public key and set its owner-trust:
  #       gpg --recv-keys 0x38E0DD4F8A698F6A && \
  #         echo "0x38E0DD4F8A698F6A:6:" | gpg --import-ownertrust
  #   * git: `git config --global user.signingkey 0x38E0DD4F8A698F6A` and
  #     `commit.gpgsign true`.
  miscBox = remoteGpgSocket: name: {
    HostName = "${name}.dev.balena.io";
    User = "klutchell";
    ForwardAgent = sshAgentSocket;
    RemoteForward = "${remoteGpgSocket} ${localGpgExtraSocket}";
  };
in {
  # Nix OpenSSH, not Apple's: Apple's ssh has no FIDO provider, so it cannot
  # use an ed25519-sk key.
  programs.ssh = {
    enable = true;
    package = pkgs.openssh;
    enableDefaultConfig = false;
    includes = [
      "~/.orbstack/ssh/config"
    ];
    settings = {
      "github.com" = {
        HostName = "github.com";
        IdentityFile = "~/.ssh/id_ed25519_sk";
        IdentitiesOnly = "yes";
        IdentityAgent = sshAgentSocket;
        # Load the key into the nix agent on first use, so it is present to be
        # forwarded to misc1/misc2.
        AddKeysToAgent = "yes";
        # One touch per 10 min: later git calls reuse the authenticated connection.
        ControlMaster = "auto";
        ControlPath = "~/.ssh/cm-%C";
        ControlPersist = "10m";
      };
      # TODO(kyle): confirm each remote UID with `ssh misc<N> id -u`.
      "misc1" = miscBox "/run/user/1004/gnupg/S.gpg-agent" "misc1";
      "misc2" = miscBox "/run/user/1004/gnupg/S.gpg-agent" "misc2";
    };
  };

  # The nix ssh-agent, at a fixed socket path. `-D` keeps it in the foreground
  # so launchd supervises it. ssh-agent refuses to bind over an existing
  # socket file, so remove a stale one (from a crash or reboot) first.
  launchd.agents.ssh-agent = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.bash}/bin/bash"
        "-c"
        ''rm -f "${sshAgentSocket}" && exec ${config.programs.ssh.package}/bin/ssh-agent -D -a "${sshAgentSocket}"''
      ];
      KeepAlive = {
        Crashed = true;
        SuccessfulExit = false;
      };
      ProcessType = "Background";
      RunAtLoad = true;
    };
  };
}
