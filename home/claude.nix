{config, ...}: let
  # The private repo holds the content. This repo is public, so it only links
  # to the checkout. Out-of-store links make checkout edits apply at once.
  repo = "${config.home.homeDirectory}/src/klutchell/claude-config";
  link = path: {
    source = config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
    # An older installer made these same links; replace them.
    force = true;
  };
in {
  home.file.".claude/CLAUDE.md" = link "global-instructions.md";
  home.file.".claude/rules" = link "rules";
}
