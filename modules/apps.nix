{pkgs, ...}: {
  ##########################################################################
  #
  #  Install all apps and packages here.
  #
  #  NOTE: Your can find all available options in:
  #    https://daiderd.com/nix-darwin/manual/index.html
  #
  # Feel free to modify this file to fit your needs.
  #
  ##########################################################################

  # Install packages from nix's official package repository.
  #
  # The packages installed here are available to all users, and are reproducible across machines, and are rollbackable.
  # But on macOS, it's less stable than homebrew.
  #
  # Related Discussion: https://discourse.nixos.org/t/darwin-again/29331
  environment.systemPackages = with pkgs; [
    git
  ];

  # To make this work, homebrew need to be installed manually, see https://brew.sh
  #
  # The apps installed by homebrew are not managed by nix, and not reproducible!
  # But on macOS, homebrew has a much larger selection of apps than nixpkgs, especially for GUI apps!
  homebrew = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;

    onActivation = {
      autoUpdate = true;
      upgrade = true;
      # 'zap': uninstalls all formulae(and related files) not listed here.
      cleanup = "zap";
      # Homebrew 5.1.x's bundle-subcommand refactor made `brew bundle install
      # --cleanup` require an explicit force flag. nix-darwin doesn't pass it yet
      # (fix is unmerged PR nix-darwin#1774), so add it ourselves. Remove once
      # #1774 lands and the flake input is updated past it.
      extraFlags = ["--force-cleanup"];
      extraEnv = {
        HOMEBREW_NO_ANALYTICS = "1";
        HOMEBREW_NO_ENV_HINTS = "1";
      };
    };

    # Applications to install from Mac App Store using mas.
    # You need to install all these Apps manually first so that your apple account have records for them.
    # otherwise Apple Store will refuse to install them.
    # For details, see https://github.com/mas-cli/mas
    masApps = {
      # TODO Feel free to add your favorite apps here.

      # Xcode = 497799835;
      # Wechat = 836500024;
      # NeteaseCloudMusic = 944848654;
      # QQ = 451108668;
      # WeCom = 1189898970;  # Wechat for Work
      # TecentMetting = 1484048379;
      # QQMusic = 595615424;
      Bitwarden = 1352778147;
      Dropover = 1355679052;
      Hyperspace = 6739505345;
      Parachute = 6748614170;
      # Perplexity = 6714467650;
      SaveToRaindrop = 1549370672;
      SaveToReader = 1640236961;
      SimpleLoginForSafari = 6475835429;
      # FolderPreview = 6698876601;
      Uplock = 6469049274;
      uBlockOriginLite = 6745342698;
    };

    taps = [
      "homebrew/cask"
      # Homebrew 6+ refuses untrusted third-party taps; this replaces `brew trust docker/tap`.
      {
        name = "docker/tap";
        trusted = true;
      }
      # arbitre is not in homebrew-core; the repo doubles as its tap.
      {
        name = "jdx/arbitre";
        clone_target = "https://github.com/jdx/arbitre";
        trusted = true;
      }
    ];

    # `brew install`
    brews = [
      "wget" # download tool
      "aria2" # download tool
      "httpie" # http client
      "diffutils" # diff tool
      "mas" # Mac App Store CLI
      "sem-cli" # Semantic version control
      # "bitwarden-cli" # The command line vault (Windows, macOS, & Linux).
      "ykman" # YubiKey manager
      "worktrunk" # Git worktree management CLI
      "mole" # Deep clean and optimize your Mac. (https://github.com/tw93/Mole)
      "dockerfmt" # Dockerfile formatter; move to nixpkgs (home/core.nix) at 1.0+
      "container" # Apple's Linux container CLI (https://github.com/apple/container)
    ];

    # `brew install --cask`
    casks = [
      # # https://nikitabobko.github.io/AeroSpace/guide#installation
      # "nikitabobko/tap/aerospace"
      "appcleaner"
      "bb" # agent IDE, experimenting
      # "brave-browser"
      "cloudflare-warp"
      "claude"
      "claude-code@latest"
      "cryptomator"
      "docker/tap/sbx" # Docker Sandboxes CLI, for the sbx-orca Orca plugin
      # "docker-desktop"
      "esphome-device-builder"
      "etcher"
      "ghostty"
      # "google-drive"
      "herdr-app" # agent terminal app, experimenting
      "homebrew-app"
      "iina"
      "jdx/arbitre/arbitre" # GitHub Actions linter and runner
      # "logi-options+"
      "league-of-legends" # installer only
      "lm-studio"
      "macfuse"
      "magicquit"
      "mole-app"
      "monitorcontrol"
      "multipass"
      "notion"
      "notion-calendar"
      "openvpn-connect"
      "stablyai/orca/orca"
      "podman-desktop"
      "protonvpn"
      "setapp"
      "signal"
      "spotify"
      "sprites" # sprite CLI; nixpkgs rc43 lacks --json and exec flags the Orca plugin needs
      "superduper"
      "tailscale-app"
      "tart" # macOS and Linux VMs (https://tart.run)
      "tinycast"
      "ungoogled-chromium"
      "visual-studio-code"
      "yubico-authenticator"
      "zed"
      "zoom"
    ];
  };
}
