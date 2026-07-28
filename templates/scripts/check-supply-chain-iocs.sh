#!/usr/bin/env bash
# Supply-chain IOC gate.
#
# Exit codes are load-bearing — do not collapse them:
#   0  scan ran, tree is clean
#   1  scan ran, IOC found
#   2  scan could not run (missing tool, unreadable tree)
#
# A previous revision used `hit=$(rg ... || true)`, which made a broken scanner
# indistinguishable from a clean tree and reported "passed" for three months
# after ripgrep vanished from the ubuntu-24.04 runner image.
# Never reintroduce `|| true` here.
set -uo pipefail

fail_hard() {
  echo "[security] IOC scan could not run: $1" >&2
  echo "[security] Treating as FAILURE (fail-closed)." >&2
  exit 2
}

command -v grep >/dev/null 2>&1 || fail_hard "grep not found on PATH"
command -v mktemp >/dev/null 2>&1 || fail_hard "mktemp not found on PATH"

# grep -E patterns, one per line.
patterns_file=$(mktemp) || fail_hard "mktemp failed"
trap 'rm -f "$patterns_file"' EXIT

cat > "$patterns_file" <<'PATTERNS'
axios@1\.14\.1
axios@0\.30\.4
plain-crypto-js@4\.2\.1
"axios"[[:space:]]*:[[:space:]]*"1\.14\.1"
"axios"[[:space:]]*:[[:space:]]*"0\.30\.4"
"plain-crypto-js"[[:space:]]*:[[:space:]]*"4\.2\.1"
sfrclak\.com
142\.11\.206\.73
com\.apple\.act\.mond
/tmp/ld\.py
6202033\.vbs
6202033\.ps1
PATTERNS

[[ -s "$patterns_file" ]] || fail_hard "pattern list is empty"

includes=(--include='*.txt' --include='*.md' --include='*.yml' --include='*.yaml'
          --include='*.json' --include='*.lock' --include='*.toml' --include='*.cfg'
          --include='*.ini' --include='*.sh' --include='*.py' --include='*.js'
          --include='*.ts' --include='*.xml')

exclude_dirs=(--exclude-dir=.git --exclude-dir=.venv --exclude-dir=venv
              --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=build
              --exclude-dir=__pycache__ --exclude-dir=.pytest_cache
              # Agent/editor config: local, gitignored, never a dependency
              # source. Scanning it yields false positives from allowlisted
              # test commands that quote indicator strings verbatim.
              --exclude-dir=.claude --exclude-dir=.vscode --exclude-dir=.idea)

# The detector files themselves carry every indicator as literal data.
# Without this the gate flags its own source and fails on a clean tree.
exclude_self=(--exclude='check-supply-chain-iocs.*')

scan_root="${1:-.}"
[[ -d "$scan_root" ]] || fail_hard "scan root '$scan_root' is not a directory"

matches=$(grep -rEn -f "$patterns_file" \
  "${includes[@]}" "${exclude_dirs[@]}" "${exclude_self[@]}" \
  -- "$scan_root")
rc=$?

case "$rc" in
  0)
    echo "[security] Supply-chain IOC check FAILED — indicators found:"
    echo "$matches" | sort -u
    exit 1
    ;;
  1)
    echo "[security] Supply-chain IOC check passed (scanner verified, tree clean)."
    exit 0
    ;;
  *)
    fail_hard "grep exited with status $rc"
    ;;
esac
