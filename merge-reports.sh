#!/usr/bin/env bash
# Merge the npb reports of several systems into one.
# usage: merge-reports.sh <logs url> <system>...
# Reads npb_<system>.md from the current directory. A system without a report
# is listed as not finished.
# Environment: PR (number) and PR_COMMIT (its tested commit), REPO (owner/name)
# and REPO_COMMIT (the npb-gha that ran)
set -euo pipefail

logs=$1
shift

pr=${PR#\#}
nixpkgs=https://github.com/NixOS/nixpkgs
commit="[\`$PR_COMMIT\`]($nixpkgs/commit/$PR_COMMIT) ([subsequent changes]($nixpkgs/compare/$PR_COMMIT..pull/$pr/head))"
version="[\`${REPO_COMMIT::7}\`](https://github.com/$REPO/commit/$REPO_COMMIT)"

first=
flags=
for system in "$@"; do
  [[ -s npb_$system.md ]] || continue
  first=${first:-$system}
  flags+=" -s $system"
done
[[ -n $first ]] || { echo "no reports found" >&2; exit 1; }

# heading, command and legend, which only differ in the system
sed '/^### `/,$d' "npb_$first.md" \
  | awk -v old=" -s $first" -v new="$flags" -v logs="$logs" \
      -v commit="$commit" -v version="$version" '
      !command && /^npb / && (i = index($0, old)) {
        $0 = substr($0, 1, i - 1) new substr($0, i + length(old))
        command = 1
      }
      !legend && /^<details><summary>Expand this for a legend/ {
        print "Commit: " commit "\n"
        print "Logs: " logs "\n"
        legend = 1
      }
      { print }
      NR == 1 { print "\nGenerated using [`npb-gha`](https://github.com/iedame/npb-gha) (" version ")" }'

for system in "$@"; do
  if [[ -s npb_$system.md ]]; then
    sed -n '/^### `/,$p' "npb_$system.md"
  else
    # shellcheck disable=SC2016 # the backticks are Markdown
    printf '### `%s`\n\n:warning: npb did not finish, see the logs.\n' "$system"
  fi
  echo
done
