{
  pkgs,
  git-hooks,
  system,
  runtimes,
  src,
}:

let
  # Prek selects staged files at commit time and tracked files with --all-files.
  # Let every hook inspect the paths it receives, including modified files.
  preCommit = git-hooks.lib.${system}.run {
    inherit src;
    package = pkgs.prek;
    hooks = {
      detect-private-keys = {
        enable = true;
        args = [ "--" ];
      };
      check-merge-conflicts = {
        enable = true;
        args = [
          "--assume-in-merge"
          "--"
        ];
      };
      check-added-large-files = {
        enable = true;
        args = [
          "--maxkb=500"
          "--enforce-all"
          "--"
        ];
      };
      nixfmt = {
        enable = true;
        package = pkgs.nixfmt;
        args = [ "--" ];
      };
      node-tests = {
        enable = false;
        name = "node-test";
        entry = "${runtimes.pnpm}/bin/pnpm test";
        files = "^(apps|packages)/.*\\.tsx?$";
        pass_filenames = false;
      };

      # oxlint = {
      #   enable = true;
      #   package = pkgs.oxlint;
      #   settings.fix = [ "safe" ];
      # };

      # oxfmt = {
      #   enable = true;
      #   package = pkgs.oxfmt;
      #   after = [ "oxlint" ];
      #   settings.mode = "write";
      #   types_or = [
      #     "javascript"
      #     "jsx"
      #     "ts"
      #     "tsx"
      #     "css"
      #     "json"
      #   ];
      # };

      # biome = {
      #   enable = true;
      #   name = "biome";
      #   package = pkgs.biome;
      #   entry = "${pkgs.biome}/bin/biome check --write --files-ignore-unknown=true --no-errors-on-unmatched";
      #   pass_filenames = true;
      # };

      betterleaks = rec {
        enable = true;
        name = "betterleaks";
        package = pkgs.betterleaks;
        entry = "${package}/bin/betterleaks";
        args =
          if pkgs.lib.versionAtLeast package.version "2.0.0" then
            [
              "fs"
              "--redact"
              "--"
            ]
          else
            [
              "dir"
              "--redact"
              "--verbose"
              "--"
            ];
      };
      semgrep = rec {
        enable = true;
        name = "semgrep";
        package = pkgs.semgrep;
        # Explicit "scan" preserves -- for paths starting with a dash.
        entry = "${package}/bin/semgrep scan --config=p/default --config=p/typescript --config=p/javascript --config=p/react --metrics=off --error";
        args = [ "--" ];
        require_serial = true;
      };
      zizmor = {
        enable = true;
        package = pkgs.zizmor;
        args = [ "--" ];
        files = "^(\\.github/workflows/[^/]+|(.*/)?action)\\.ya?ml$";
      };
    };
  };
in
{
  inherit (preCommit) enabledPackages shellHook;
  prek = pkgs.writeShellApplication {
    name = "prek";
    runtimeInputs = [ preCommit.config.gitPackage ] ++ preCommit.enabledPackages;
    text =
      let
        configDir = pkgs.linkFarm "prek-config" {
          ".pre-commit-config.yaml" = preCommit.config.configFile;
        };
      in
      ''
        exec ${pkgs.lib.getExe preCommit.config.package} run \
          --config ${configDir}/.pre-commit-config.yaml --all-files "$@"
      '';
  };
}
