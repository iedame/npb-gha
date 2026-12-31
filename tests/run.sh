#!/usr/bin/env bash
# Tests of the scripts, with the reports of a real run.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "merge-reports.sh: three reports and a missing one"
(cd merge && bash ../../merge-reports.sh LOGS x86_64-linux aarch64-linux aarch64-darwin riscv64-linux) > "$tmp/merged.md"
diff merge/expected.md "$tmp/merged.md"

echo "merge-reports.sh: no reports"
if (cd "$tmp" && bash "$OLDPWD/../merge-reports.sh" LOGS x86_64-linux) 2> /dev/null; then
  echo "should have failed"
  exit 1
fi

echo "failed-logs.sh: one log, one without, and a workflow command in the log"
mkdir "$tmp/bin"
cat > "$tmp/bin/nix" <<'NIX'
#!/bin/sh
case $2 in
  *-good-1.0.drv) printf 'building\n::error::from the build\n' ;;
  *) exit 1 ;;
esac
NIX
chmod +x "$tmp/bin/nix"
a=/nix/store/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
printf '%s\n' "building  $a-good-1.0.drv" "failed    $a-good-1.0.drv" "failed    $a-gone-2.0.drv" \
  "built     $a-fine-3.0.drv" > "$tmp/npb.log"
PATH=$tmp/bin:$PATH bash ../failed-logs.sh "$tmp/npb.log" "$tmp/logs" > "$tmp/out"
[[ $(ls "$tmp/logs") == good-1.0-aaaaaaaa.log ]]
grep -q "no log available for $a-gone-2.0.drv" "$tmp/out"
# the command is only harmless between stop-commands and its token
token=$(sed -n 's/^::stop-commands:://p' "$tmp/out")
[[ -n $token ]]
sed -n "/^::stop-commands::$token\$/,/^::$token::\$/p" "$tmp/out" | grep -q '^::error::from the build$'
[[ $(grep -c '^::error::' "$tmp/out") == 1 ]]

echo "failed-logs.sh: nothing failed"
echo "built     $a-fine-3.0.drv" > "$tmp/npb.log"
[[ $(bash ../failed-logs.sh "$tmp/npb.log" "$tmp/none") == "No failed builds." ]]

echo "all passed"
