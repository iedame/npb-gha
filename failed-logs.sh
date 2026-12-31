#!/usr/bin/env bash
# Show the logs of the builds that npb reported as failed.
# usage: failed-logs.sh <npb output> <directory>
# Prints the end of each log and saves the full logs in the directory.
set -euo pipefail

output=$1
dir=$2
lines=200

drvs=$(sed -nE 's|^failed +(/nix/store/[^ ]+\.drv).*|\1|p' "$output" | sort -u)
if [[ -z $drvs ]]; then
  echo "No failed builds."
  exit
fi

mkdir -p "$dir"
for drv in $drvs; do
  file=$(basename "$drv" .drv)
  name=${file#*-}
  log=$dir/$name-${file:0:8}.log
  echo "::group::$name"
  if nix log "$drv" > "$log" 2> /dev/null && [[ -s $log ]]; then
    # build output must not be read as workflow commands
    token=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
    echo "::stop-commands::$token"
    echo "$drv (last $lines lines)"
    tail -n "$lines" "$log"
    echo
    echo "::$token::"
  else
    echo "no log available for $drv"
    rm -f "$log"
  fi
  echo "::endgroup::"
done
