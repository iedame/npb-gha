{
  description = "Run npb on nixpkgs pull requests in GitHub Actions";

  # flake.lock decides which npb the workflow runs
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      eachSystem =
        f:
        lib.genAttrs [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ] (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = eachSystem (pkgs: {
        inherit (pkgs) npb;
      });

      formatter = eachSystem (pkgs: pkgs.nixfmt-tree);

      checks = eachSystem (
        pkgs:
        let
          check =
            name: tools: script:
            pkgs.runCommand name { nativeBuildInputs = tools; } ''
              cp -r --no-preserve=mode ${self} repo
              cd repo
              ${script}
              touch $out
            '';
        in
        {
          inherit (pkgs) npb;

          format = check "format" [ pkgs.nixfmt ] "nixfmt --check flake.nix";

          scripts = check "scripts" [ pkgs.shellcheck ] "shellcheck *.sh tests/*.sh";

          workflows = check "workflows" [ pkgs.actionlint pkgs.shellcheck pkgs.zizmor ] ''
            actionlint .github/workflows/*.yml
            zizmor --offline .github
          '';

          # what the scripts look for in npb's output and in the command it runs
          npb-output = check "npb-output" [ ] ''
            while IFS= read -r text; do
              grep -rqF -- "$text" ${pkgs.npb.src}/src || {
                echo "npb ${pkgs.npb.version} no longer has: $text"
                exit 1
              }
            done < tests/npb-output.txt
          '';

          tests = check "tests" [ pkgs.procps ] "bash tests/run.sh";
        }
      );
    };
}
