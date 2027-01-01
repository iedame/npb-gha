#!/usr/bin/env bash
# Run npb and stop building when the time is up.
# usage: run-npb.sh <seconds> <report> <npb argument>...
# GitHub stops a job after 6 hours and nothing of it is kept. When only the
# "nix build" of npb is stopped, npb still writes its report.
set -euo pipefail

limit=$1
report=$2
shift 2

# before the builds, so that an error here does not lose their report
sandbox=$(nix config show sandbox)

start=$SECONDS
stopped=
nix run .#npb -- "$@" > "$report" &
npb=$!
while kill -0 "$npb" 2> /dev/null; do
  if ((SECONDS - start >= limit)); then
    # npb can start more than one, so keep looking until it exits
    for pid in $(pgrep -P "$npb" -f ' build .*--stdin' || true); do
      # SIGKILL: after another signal nix could report its builds as failed
      kill -KILL "$pid" 2> /dev/null || continue
      [[ -n $stopped ]] || echo "Time is up, stopping the builds." >&2
      stopped=1
    done
  fi
  sleep 2
done
wait "$npb"

# only on macOS, because it is always true on Linux
sed "/^### \`.*-darwin\`\$/s/\$/ (sandbox = $sandbox)/" "$report" > "$report.tmp"
mv "$report.tmp" "$report"

if [[ -n $stopped ]]; then
  note=":warning: The builds were stopped after $((limit / 60)) minutes. ❔ can also mean that a build did not finish."
  awk -v note="$note" '{ print } /^### `/ { print "\n" note }' "$report" > "$report.tmp"
  mv "$report.tmp" "$report"
fi
