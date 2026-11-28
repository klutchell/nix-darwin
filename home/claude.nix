{
  config,
  lib,
  ...
}: let
  # The private repo holds the content and its installer. This repo is public,
  # so it only runs the installer.
  install = "${config.home.homeDirectory}/src/klutchell/private-skills/install.sh";
in {
  # Run after home-manager's own links are in place.
  home.activation.privateSkills = lib.hm.dag.entryAfter ["linkGeneration"] ''
    if [[ -x "${install}" ]]; then
      run "${install}"
    else
      warnEcho "${install} is missing, skipping Claude Code instructions and skills"
    fi
  '';
}
