#!/usr/bin/env bash
# Tests of the scripts, with the reports of a real run.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

export PR='#123456' PR_COMMIT=1111111111111111111111111111111111111111
export REPO=someone/npb-gha REPO_COMMIT=2222222222222222222222222222222222222222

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

# a stand-in for npb: starts a "nix build" that takes $BUILD seconds
cat > "$tmp/bin/nix" <<'NIX'
#!/bin/sh
case $1 in
  config) echo relaxed ;;
  run)
    shift 3
    "$0" build --stdin && echo finished >&2
    printf '## heading\n\n### `%s`\n\nresult of %s\n' "${SYSTEM:-x86_64-linux}" "$*"
    exit "${STATUS:-0}"
    ;;
  build)
    while [ "$BUILD" -gt 0 ]; do
      sleep 1
      BUILD=$((BUILD - 1))
    done
    ;;
esac
NIX

echo "run-npb.sh: done in time"
BUILD=1 PATH=$tmp/bin:$PATH bash ../run-npb.sh 60 "$tmp/report.md" --base a --head b 2> "$tmp/err"
[[ $(< "$tmp/err") == finished ]]
[[ $(tail -n 1 "$tmp/report.md") == "result of --base a --head b" ]]
! grep -q stopped "$tmp/report.md" || exit 1
grep -qxF "### \`x86_64-linux\`" "$tmp/report.md"

echo "run-npb.sh: sandbox mode on darwin"
SYSTEM=aarch64-darwin BUILD=0 PATH=$tmp/bin:$PATH bash ../run-npb.sh 60 "$tmp/report.md" 2> /dev/null
grep -qxF "### \`aarch64-darwin\` (sandbox = relaxed)" "$tmp/report.md"

echo "run-npb.sh: stopped"
# macOS has pgrep, but not inside of Nix builds
if command -v pgrep > /dev/null; then
  SYSTEM=aarch64-darwin BUILD=60 PATH=$tmp/bin:$PATH bash ../run-npb.sh 3 "$tmp/report.md" --base a 2> "$tmp/err"
  ! grep -q finished "$tmp/err" || exit 1
  [[ $(grep -c "builds were stopped" "$tmp/report.md") == 1 ]]
  grep -qxF "### \`aarch64-darwin\` (sandbox = relaxed)" "$tmp/report.md"
  [[ $(tail -n 1 "$tmp/report.md") == "result of --base a" ]]
else
  echo "skipped: no pgrep"
fi

echo "run-npb.sh: npb fails"
if STATUS=1 BUILD=0 PATH=$tmp/bin:$PATH bash ../run-npb.sh 60 "$tmp/report.md" 2> /dev/null; then
  echo "should have failed"
  exit 1
fi

echo "all passed"
