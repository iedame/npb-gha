# npb-gha

Run [npb](https://github.com/samestep/npb) on nixpkgs pull requests in GitHub Actions.

npb builds the affected packages before and after a pull request, so the report shows which builds it fixes, which it breaks and which were already failing. This repository runs it on `x86_64-linux`, `aarch64-linux` and `aarch64-darwin` and merges the results into one report.

For routine updates, [nixpkgs-review-gha](https://github.com/Defelo/nixpkgs-review-gha) is usually enough and faster: npb evaluates nixpkgs twice on each system, which takes more than 10 minutes even for one small package.

## Setup

1. Fork this repository.
2. Enable the workflows in the "Actions" tab of your fork. `auto-retry` may need to be enabled separately.
3. Optional: set up [posting](#posting-the-report).

## Usage

Open the `npb` workflow in the "Actions" tab, click on "Run workflow" and enter the number of the pull request. Or use the GitHub CLI:

```sh
gh workflow run npb.yml -R YOUR_USERNAME/npb-gha -f pr=123456
```

| Input | Default | |
|---|---|---|
| `pr` | | Pull request number |
| `x86_64-linux`, `aarch64-linux` | `true` | Run on these systems |
| `aarch64-darwin` | `yes_sandbox_relaxed` | Run on `aarch64-darwin` with this Nix sandbox mode: `yes_sandbox_false`, `yes_sandbox_relaxed` or `yes_sandbox_true`. `no` skips it |
| `tests` | `true` | Also build `passthru.tests` of the affected packages |
| `packages` | | Only build these packages, separated by spaces |
| `allow-insecure` | `false` | Also build packages marked as insecure |
| `allow-broken` | `false` | Also build packages marked as broken |
| `allow-unsupported` | `false` | Also build packages that do not support the system |
| `time-limit` | `315` | Stop building after this many minutes (at most 345) |
| `post-result` | `true` | Post the report on the pull request, if `GH_TOKEN` is set |

Packages with an unfree license are always built.

The report is on the page of the run and in its `report` artifact.

The logs of failed builds are in the job's "logs of failed builds" step. The full logs can be downloaded from the page of the run as `logs_<system>`.

GitHub stops a job after 6 hours, and then there would be no report at all. So the workflow stops the builds before that, after `time-limit` minutes. The report then has a note, and packages that were not finished are shown as ❔.

If a job fails, for example because of a download error, it is retried once. If it fails again, the report lists that system as not finished. Without `auto-retry` there is no report after a failed job until you use "Re-run failed jobs" on the page of the run.

## Posting the report

Without a token nothing is posted. You can post a report yourself:

```sh
gh run download RUN_ID -R YOUR_USERNAME/npb-gha -n report
gh pr comment 123456 -R NixOS/nixpkgs -F report.md
```

To post reports automatically, create a [classic personal access token](https://github.com/settings/tokens) with the `public_repo` scope and save it as a repository secret with the name `GH_TOKEN`. The comments are then posted from your account.

> [!WARNING]
> A token with the `public_repo` scope can write to all public repositories you have access to. It is only used in the job that posts the report, which does not build or run anything from the pull request.

## How it works

The runners have little disk space outside `/nix`, and `npb --pr` would download most of the history of nixpkgs. So the workflow fetches only the merge commit of the pull request and its parents, and runs npb on those two commits.

`flake.lock` pins the version of npb. Dependabot opens a pull request when nixpkgs has a newer one.

## Development

`nix flake check` lints the scripts and workflows, runs the tests of the scripts, and checks that npb still has what the scripts look for. It also runs on every push to `main` and every pull request.

## Acknowledgments

The disk and Nix setup of the runners and the structure of the flake checks come from [nixpkgs-review-gha](https://github.com/Defelo/nixpkgs-review-gha) by Defelo.
