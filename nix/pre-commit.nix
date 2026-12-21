{ pkgs, git-hooks, system, runtimes, src }:

let
  # The installed hooks keep their commit-time behavior. The CLI receives
  # tracked paths from prek, including files with no staged changes.
  mkHooks = { allFiles }: git-hooks.lib.${system}.run {
    inherit src;
    package = pkgs.prek;
    hooks = {
      detect-private-keys = {
        enable = true;
        args = pkgs.lib.optional allFiles "--";
      };
      check-merge-conflicts = {
        enable = true;
        args = pkgs.lib.optionals allFiles [ "--assume-in-merge" "--" ];
      };
      check-added-large-files = {
        enable = true;
        args = [ "--maxkb=500" ] ++ pkgs.lib.optionals allFiles [ "--enforce-all" "--" ];
      };
      nixfmt = {
        enable = true;
        package = pkgs.nixfmt;
        args = pkgs.lib.optional allFiles "--";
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
        args = if allFiles
          then [ "dir" "--redact" "--verbose" "--" ]
          else [ "git" "--pre-commit" "--redact" "--staged" "--verbose" ];
        pass_filenames = allFiles;
      };
      semgrep = rec {
        enable = true;
        name = "semgrep";
        package = pkgs.semgrep;
        # Explicit "scan" preserves -- for paths starting with a dash.
        entry = "${package}/bin/semgrep scan --config=p/default --config=p/typescript --config=p/javascript --config=p/react --metrics=off --error";
        args = if allFiles then [ "--" ] else [ "." ];
        pass_filenames = allFiles;
        require_serial = true;
      };
      zizmor = {
        enable = true;
        package = pkgs.zizmor;
        args = [ "--collect=workflows,actions" ] ++ (if allFiles then [ "--" ] else [ "." ]);
        files = if allFiles
          then "^(\\.github/workflows/[^/]+|(.*/)?action)\\.ya?ml$"
          else "^\\.github/(workflows|actions)/.*";
        pass_filenames = allFiles;
      };
    };
  };
  preCommit = mkHooks { allFiles = false; };
  tracked = mkHooks { allFiles = true; };
in
{
  inherit (preCommit) enabledPackages shellHook;
  prek = pkgs.writeShellApplication {
    name = "prek";
    runtimeInputs = [ tracked.config.gitPackage ] ++ tracked.enabledPackages;
    text = let
      configDir = pkgs.linkFarm "prek-config" { ".pre-commit-config.yaml" = tracked.config.configFile; };
    in ''
      exec ${pkgs.lib.getExe tracked.config.package} run \
        --config ${configDir}/.pre-commit-config.yaml --all-files "$@"
    '';
  };
}
