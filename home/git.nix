{
  config,
  lib,
  pkgs,
  ...
}: let
  gitSignPush = pkgs.writeShellApplication {
    name = "git-sign-push";
    runtimeInputs = [config.programs.git.package pkgs.gnugrep];
    text = builtins.readFile ./scripts/git-sign-push.sh;
  };
  claudeReviewGates = pkgs.writeShellApplication {
    name = "claude-review-gates";
    runtimeInputs = [pkgs.jq pkgs.gnugrep pkgs.coreutils];
    text = builtins.readFile ./scripts/claude-review-gates.sh;
  };
in {
  home.packages = [gitSignPush claudeReviewGates];

  # `programs.git` will generate the config file: ~/.config/git/config
  # to make git use this config file, `~/.gitconfig` should not exist!
  #
  #    https://git-scm.com/docs/git-config#Documentation/git-config.txt---global
  home.activation.removeExistingGitconfig = lib.hm.dag.entryBefore ["checkLinkTargets"] ''
    rm -f ~/.gitconfig
  '';

  programs.git = {
    enable = true;
    # lfs.enable = true;
    package = pkgs.gitFull;

    ignores = [
      ".DS_Store"
      "*.pyc"
      "node_modules/"
      ".envrc"
      ".direnv*"
      ".devenv*"
      "devenv.*"
      ".env"
      ".cursor/"
      ".cursorrules"
      ".vscode/"
      ".claude/"
      "CLAUDE.md"
      "CLAUDE.local.md"
      ".beads/"
      ".quint/"
      ".claude-tasks/"
      ".mcp/"
      ".orca/"
    ];

    # includes = [
    #   {
    #     # use diffrent email & name for work
    #     path = "~/work/.gitconfig";
    #     condition = "gitdir:~/work/";
    #   }
    # ];

    signing = {
      format = "openpgp";
      key = "0x38E0DD4F8A698F6A";
      signByDefault = true;
    };

    settings = {
      user = {
        name = "Kyle Harding";
        email = "kyle@balena.io";
      };
      alias = {
        # common aliases
        br = "branch";
        co = "checkout";
        st = "status";
        ls = "log --pretty=format:\"%C(yellow)%h%Cred%d\\\\ %Creset%s%Cblue\\\\ [%cn]\" --decorate";
        ll = "log --pretty=format:\"%C(yellow)%h%Cred%d\\\\ %Creset%s%Cblue\\\\ [%cn]\" --decorate --numstat";
        cm = "commit -m";
        ca = "commit -am";
        dc = "diff --cached";
        amend = "commit --amend '-S'";

        # aliases for submodule
        update = "submodule update --init --recursive";
        foreach = "submodule foreach";
      };
      core = {
        editor = "nano";
        # Every git process uses the nix ssh, whatever its PATH. Apple's ssh
        # cannot use the ed25519-sk key on the YubiKey.
        sshCommand = "${config.programs.ssh.package}/bin/ssh";
      };
      color = {
        ui = true;
      };
      push = {
        default = "current";
        autoSetupRemote = true;
      };
      url = {
        "https://github.com/".insteadOf = "git@github.com:";
        # Identity rule: push URLs try pushInsteadOf first, so pushes stay on SSH.
        "git@github.com:".pushInsteadOf = "git@github.com:";
      };
      pull = {
        ff = "only";
        rebase = true;
      };
      init = {
        defaultBranch = "main";
      };
      sendemail = {
        from = "Kyle Harding <kyle@balena.io>";
        chainreplyto = false;
        smtpencryption = "tls";
        smtpserver = "smtp.gmail.com";
        smtpserverport = 587;
        smtpuser = "kyle@balena.io";
      };
    };
  };
}
