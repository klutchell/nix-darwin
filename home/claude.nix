{
  config,
  lib,
  ...
}: let
  # The private repo holds the content. This repo is public, so it declares
  # only the links. Out-of-store links let Claude Code edit the files in place.
  src = "${config.home.homeDirectory}/src/klutchell/private-skills";
  link = path: config.lib.file.mkOutOfStoreSymlink "${src}/${path}";

  # ~/.claude/skills also holds links from other tools, so link each skill on
  # its own instead of the whole directory.
  skills = [
    "balena-img-inspect"
    "balena-versionist"
    "bump-dep"
    "daily-accomplishment-summary"
    "kyle-voice"
    "morning-zulip-catchup"
    "pm"
    "sandbox-forensics"
    "standup"
    "tracking-security-fixes"
  ];
in {
  home.file =
    {
      # The repo copy avoids the name CLAUDE.md: Claude Code would load a file
      # with that name as project memory inside the private repo.
      ".claude/CLAUDE.md".source = link "global-instructions.md";
      ".claude/rules".source = link "rules";
    }
    // lib.genAttrs (map (s: ".claude/skills/${s}") skills) (path: {
      source = link (lib.removePrefix ".claude/skills/" path);
    });
}
