#!/usr/bin/env bash
# Merge the npb reports of several systems into one.
# usage: merge-reports.sh <logs url> <system>...
# Reads npb_<system>.md from the current directory. A system without a report
# is listed as not finished.
set -euo pipefail

logs=$1
shift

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
  | awk -v old=" -s $first" -v new="$flags" -v logs="$logs" '
      !command && /^npb / && (i = index($0, old)) {
        $0 = substr($0, 1, i - 1) new substr($0, i + length(old))
        command = 1
      }
      !legend && /^<details><summary>Expand this for a legend/ {
        print "Logs: " logs "\n"
        legend = 1
      }
      { print }
      NR == 1 { print "\nGenerated using [`npb-gha`](https://github.com/iedame/npb-gha)" }'

for system in "$@"; do
  if [[ -s npb_$system.md ]]; then
    sed -n '/^### `/,$p' "npb_$system.md"
  else
    # shellcheck disable=SC2016 # the backticks are Markdown
    printf '### `%s`\n\n:warning: npb did not finish, see the logs.\n' "$system"
  fi
  echo
done
