{
  pkgs,
  config,
  lib,
  ...
}: let
  # One-shot claude for commit messages: no tools, no saved session. The flags
  # come from `wt config --help`.
  claudeQuick = "MAX_THINKING_TOKENS=0 claude -p --no-session-persistence --model=haiku --tools='' --safe-mode --setting-sources=user --system-prompt=''";
in {
  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  home.sessionVariables = {
    NNN_PLUG = "p:preview-tui";
    NNN_FIFO = "/tmp/nnn.fifo";

    # CLAUDE_CODE_EFFORT_LEVEL = "max";
    # CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING = "1";
    CLAUDE_CODE_NO_FLICKER = "1";

    # Route docker/docker-compose/balena build at the podman machine's API
    # socket, so all three work without Docker Desktop or OrbStack. The path is
    # deterministic: $TMPDIR (per-user, UID-derived, stable across reboots) +
    # podman/<machine>-api.sock, so we build it at shell-source time with no
    # `podman machine inspect` subprocess. `\$` keeps $TMPDIR literal in nix so
    # the shell expands it. Requires `podman machine start` to be running.
    # NOTE: the `podman/<name>-api.sock` layout is a podman v5 applehv internal;
    # re-check with `podman machine inspect --format '{{.ConnectionInfo.PodmanSocket.Path}}'`
    # after a podman major bump or if the machine is renamed off the default.
    DOCKER_HOST = "unix://\${TMPDIR}podman/podman-machine-default-api.sock";
  };

  home.packages = with pkgs; [
    # archives
    p7zip
    unzip
    xz
    zip
    zstd

    # containers & kubernetes
    buildah # Tool which facilitates building OCI images
    docker_29 # Docker CLI (without daemon; client-only by default on macOS). Was docker-client, but that aliases docker_28 which is now flagged insecure
    flyctl # Fly.io CLI
    k9s # Kubernetes CLI to manage and view your clusters in a terminal UI
    kind # Kubernetes in Docker (KIND) is a tool for running local Kubernetes clusters using Docker container "nodes"
    kubectl # Kubernetes command-line tool
    podman # Program for managing pods, containers and container images
    podman-compose # Implementation of docker-compose with podman backend
    skopeo # A command line utility for various operations on container images and image repositories
    # sprite: the "sprites" cask in modules/apps.nix supplies it, because nixpkgs lags upstream

    # gnu coreutils
    coreutils
    gawk
    gnugrep
    gnused
    gnutar

    # git
    git-crypt # transparent file encryption in git
    git-secret # store private data in git using GPG encryption
    gnupg

    # javascript & runtimes
    bun # Bun is a fast, modern package manager for JavaScript and TypeScript
    nodejs_26 # A JavaScript runtime built on Chrome's V8 JavaScript engine
    python3 # Python 3 interpreter; provides python, python3 + python-config (shadows Homebrew's python@3.x once nix leads PATH)
    uv # An extremely fast Python package and project manager, written in Rust

    # linters & formatters
    actionlint # GitHub Actions linter
    alejandra # The Uncompromising Nix Code Formatter
    hadolint # Dockerfile linter, validate inline bash scripts
    markdownlint-cli # Command Line Interface for MarkdownLint
    nil # Nix language server (required by Zed nix extension)
    nixd # Nix language server with deep evaluation support (required by Zed nix extension)
    pre-commit # A framework for managing and maintaining multi-language pre-commit hooks
    shellcheck # shell script analysis tool
    shfmt # A shell parser, formatter, and interpreter (POSIX/Bash/mksh)

    # networking
    aria2 # A lightweight multi-protocol & multi-source command-line download utility
    nmap # A utility for network discovery and security auditing
    socat # replacement of openbsd-netcat
    tio # simple TTY terminal I/O application

    # utils
    cowsay
    devenv # Define packages, languages, services, tasks, secrets, and tooling once.
    fd # simple, fast alternative to find
    file
    glow # markdown previewer in terminal
    htop # interactive process viewer
    jq # A lightweight and flexible command-line JSON processor
    fastfetch # A CLI system information tool (neofetch replacement)
    ripgrep # recursively searches directories for a regex pattern
    tree
    which
    yq-go # yaml processor https://github.com/mikefarah/yq

    # custom packages
    (callPackage ../pkgs/balena-cli.nix {})
    (callPackage ../pkgs/safe-chain.nix {})
  ];

  programs = {
    # modern vim
    neovim = {
      enable = true;
      defaultEditor = true;
      vimAlias = true;
      withNodeJs = true;
      withPython3 = true;
    };

    # A modern replacement for ‘ls’
    # useful in bash/zsh prompt, not in nushell.
    eza = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      git = true;
      icons = "auto";
    };

    # skim provides a single executable: sk.
    # Basically anywhere you would want to use grep, try sk instead.
    skim = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };

    gh = {
      enable = true;
      settings.git_protocol = "ssh";
      gitCredentialHelper.enable = true;
    };

    autojump = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };

    gpg = {
      enable = true;
    };

    direnv = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      nix-direnv = {
        enable = true;
      };
    };

    fzf = {
      enable = true;
      enableZshIntegration = true;
    };

    go = {
      enable = true;
      env = {
        # Do not set GOBIN. Go persists this file setting, and no environment
        # variable can unset it. pre-commit unsets GOBIN and points GOPATH at
        # its own hook environment, so a persisted GOBIN sends every
        # `language: golang` hook binary to the wrong directory.
        # With GOBIN unset, `go install` uses $GOPATH/bin — the same path.
        GOPATH = [
          "${config.home.homeDirectory}/go"
        ];
      };
    };

    # https://nix-community.github.io/home-manager/options.html#opt-programs.git.delta.enable
    # https://github.com/dandavison/delta
    delta = {
      enable = true;
      enableGitIntegration = true;
      # options = {
      #   features = "side-by-side";
      # };
    };

    # Terminal Emulator
    # https://github.com/ghostty-terminal/ghostty
    # NOTE: ghostty nixpkg is Linux-only; installed via homebrew cask instead
    # ghostty = {
    #   enable = true;
    #   enableBashIntegration = true;
    #   enableZshIntegration = true;
    #   settings = {
    #     macos-option-as-alt = true;
    #   };
    # };

    # Terminal UI for git
    # https://github.com/jesseduffield/lazygit
    lazygit = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      settings = {
        git.commit.signOff = true;
        customCommands = [
          {
            key = "<c-a>";
            context = "files";
            description = "AI commit message";
            # claudeQuick has no tools, so stdin carries the history and diff.
            command = ''git commit -s -F <({ git log -10 --format='%B%n---'; echo '=== staged diff'; git diff --cached; } | ${claudeQuick} "Write a commit message for the staged diff. Match the style of the recent commits above it, trailers included. Output only the raw message.")'';
            output = "log";
          }
        ];
      };
    };

    # Terminal File Manager
    # https://github.com/sxyazi/yazi
    yazi = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      settings.manager = {
        ratio = [1 2 5];
        show_hidden = true;
      };
    };

    # Terminal File Manager
    # https://github.com/jarun/nnn
    nnn = {
      enable = true;
      package = pkgs.nnn.override {withNerdIcons = true;};
      extraPackages = with pkgs; [
        bat
        ffmpegthumbnailer
        mediainfo
        nsxiv
      ];
      plugins = {
        src =
          (pkgs.fetchFromGitHub {
            owner = "jarun";
            repo = "nnn";
            rev = "f5f221f684e83aab3444c03eaf3d555cf235f572";
            hash = "sha256-5oA9BZDvIZgtsxOV4Jll6mV5+fzTiFm0jOGYta96X6U=";
          })
          + "/plugins";
        mappings = {
          p = "preview-tui";
        };
      };
      bookmarks = {
        d = "~/Documents";
        D = "~/Downloads";
        s = "~/src";
      };
    };

    # Smarter cd — tracks frecency for zoxide-powered tools like zsm
    # https://github.com/ajeetdsouza/zoxide
    zoxide = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };

    # Terminal Workspace with Batteries Included
    # https://zellij.dev/
    zellij = {
      enable = true;
      enableBashIntegration = false;
      enableZshIntegration = false;
      extraConfig = builtins.readFile ./zellij.kdl;
      # layouts = {
      #   dev = {
      #     layout = {
      #       _children = [
      #         {
      #           default_tab_template = {
      #             _children = [
      #               {
      #                 pane = {
      #                   size = 1;
      #                   borderless = true;
      #                   plugin = {
      #                     location = "zellij:tab-bar";
      #                   };
      #                 };
      #               }
      #               {"children" = {};}
      #               {
      #                 pane = {
      #                   size = 2;
      #                   borderless = true;
      #                   plugin = {
      #                     location = "zellij:status-bar";
      #                   };
      #                 };
      #               }
      #             ];
      #           };
      #         }
      #         {
      #           tab = {
      #             _props = {
      #               name = "Project";
      #               focus = true;
      #             };
      #             _children = [
      #               {
      #                 pane = {
      #                   command = "nvim";
      #                 };
      #               }
      #             ];
      #           };
      #         }
      #         {
      #           tab = {
      #             _props = {
      #               name = "Git";
      #             };
      #             _children = [
      #               {
      #                 pane = {
      #                   command = "lazygit";
      #                 };
      #               }
      #             ];
      #           };
      #         }
      #         {
      #           tab = {
      #             _props = {
      #               name = "Files";
      #             };
      #             _children = [
      #               {
      #                 pane = {
      #                   command = "yazi";
      #                 };
      #               }
      #             ];
      #           };
      #         }
      #         {
      #           tab = {
      #             _props = {
      #               name = "Shell";
      #             };
      #             _children = [
      #               {
      #                 pane = {
      #                   command = "zsh";
      #                 };
      #               }
      #             ];
      #           };
      #         }
      #       ];
      #     };
      #   };
      # };
    };
  };

  services = {
    gpg-agent = {
      enable = true;
      # Configure gpg-agent to cache keys for 24 hours
      extraConfig = ''
        default-cache-ttl 86400
        max-cache-ttl 86400
      '';
    };
  };

  # home-manager's services.gpg-agent on Darwin invokes `gpg-agent --supervised`,
  # which expects systemd's LISTEN_FDNAMES protocol that launchd doesn't provide.
  # gpg-agent also forks unconditionally in --daemon mode (--no-detach only
  # suppresses setsid, not fork), so launchd can never track the real process.
  # Upstream-recommended launchd pattern is `gpgconf --launch gpg-agent`:
  # idempotent kickstarter that spawns the agent if absent, no-ops if present,
  # exits 0 immediately. Crash recovery happens via gpg's own auto-spawn from
  # any normal-shell gpg invocation — no launchd-side supervision needed.
  launchd.agents.gpg-agent.config = lib.mkForce {
    Label = "org.nix-community.home.gpg-agent";
    EnvironmentVariables.GNUPGHOME = "${config.home.homeDirectory}/.gnupg";
    ProcessType = "Background";
    RunAtLoad = true;
    KeepAlive = false;
    ProgramArguments = [
      "${pkgs.gnupg}/bin/gpgconf"
      "--launch"
      "gpg-agent"
    ];
  };

  home.file.".safe-chain/config.json".text = builtins.toJSON {
    minimumPackageAgeHours = 24;
    npm.minimumPackageAgeExclusions = [
      "@balena/*"
      "analytics-client"
      "balena-auth"
      "balena-cli"
      "balena-compose-go"
      "balena-config-json"
      "balena-config-karma"
      "balena-deploy-request"
      "balena-device-config"
      "balena-device-init"
      "balena-errors"
      "balena-hup-action-utils"
      "balena-image-fs"
      "balena-preload"
      "balena-register-device"
      "balena-request"
      "balena-sdk"
      "balena-semver"
      "balena-settings-client"
      "balena-settings-storage"
      "balena-versionist"
      "blinking"
      "cf-worker-redirect"
      "docker-delta"
      "docker-progress"
      "docker-storage-gc"
      "docker-toolbelt"
      "dreamsheets"
      "dreamsheets-scripts"
      "drivelist"
      "etcher-sdk"
      "ext2fs"
      "fast-boot2"
      "flowzonify"
      "gdrive-access-monitor"
      "git-rebase-branches"
      "gzip-stream"
      "livepush"
      "loki-grpc-client"
      "mahler-wasm"
      "mocha-pod"
      "mountutils"
      "network-checker"
      "node-raspberrypi-usbboot"
      "node-tunnel"
      "pinejs-client-core"
      "pinejs-client-fetch"
      "pinejs-client-request"
      "pinejs-client-supertest"
      "reconfix"
      "requestmock"
      "resin-cli-form"
      "resin-cli-visuals"
      "resin-device-operations"
      "resin-doodles"
      "rindle"
      "safe-settings-bootstrap"
      "tar-utils"
      "typed-error"
      "upload-balena-release-asset"
      "versionist"
      "winusb-driver-generator"
      "zip-part-stream"
    ];
  };

  home.activation.safe-chain-setup = config.lib.dag.entryAfter ["writeBoundary"] ''
    if command -v safe-chain &> /dev/null; then
      run safe-chain setup 2>/dev/null || true
    fi
  '';

  home.file.".config/zellij/plugins/zsm.wasm".source = pkgs.fetchurl {
    url = "https://github.com/liam-mackie/zsm/releases/download/v0.4.1/zsm.wasm";
    sha256 = "026bpn09r6rsjsvrd21l0l4jzsq0cggbn9dgvammjh87q7s9yl7r";
  };

  home.file.".config/ghostty/config".text = ''
    macos-option-as-alt = true
    copy-on-select = clipboard
    scrollback-limit = 100000000
  '';

  home.file.".config/worktrunk/config.toml".text = ''
    # Worktree path: sibling directory with @ separator
    # e.g., ~/src/org/repo@feature-branch
    worktree-path = "{{ repo_path }}/../{{ repo }}@{{ branch | sanitize }}"

    [merge]
    squash = false   # keep every commit (AGENTS.md rule)
    remove = false   # keep the worktree after merge
    commit = false   # refuse a dirty tree; never auto-commit

    [commit]
    stage = "tracked"   # never auto-stage untracked files

    [commit.generation]
    command = "${claudeQuick}"
  '';

  home.file.".prettierrc".text = ''
    {
      "proseWrap": "always",
      "printWidth": 80
    }
  '';

  home.file.".config/zellij/layouts/session-picker.kdl".text = ''
    layout {
        pane size=1 borderless=true {
            plugin location="file:~/.config/zellij/plugins/zsm.wasm" {
                default_layout "dev"
                show_resurrectable_sessions true
                base_paths "/Users/kyle"
            }
        }
    }
  '';

  home.file.".config/zellij/layouts/dev.kdl".text = ''
    layout {
        default_tab_template {
            pane size=1 borderless=true {
                plugin location="zellij:tab-bar"
            }
            children
            pane size=2 borderless=true {
                plugin location="zellij:status-bar"
            }
        }

        tab focus=true {
            pane split_direction="vertical" {
                pane size="50%" {
                    command "claude"
                    name "Claude Code"
                }
                pane size="50%" {
                    command "lazygit"
                    name "lazygit"
                }
            }
            pane split_direction="vertical" size="50%" {
                pane size="50%" {
                    command "nnn"
                    args "-a"
                    name "nnn"
                }
                pane size="50%" {
                    name "terminal"
                }
            }
        }
    }
  '';
}
