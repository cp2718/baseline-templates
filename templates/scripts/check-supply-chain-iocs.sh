#!/usr/bin/env bash
set -euo pipefail

blocked_patterns=(
  'axios@1\.14\.1'
  'axios@0\.30\.4'
  'plain-crypto-js@4\.2\.1'
  '"axios"[[:space:]]*:[[:space:]]*"1\.14\.1"'
  '"axios"[[:space:]]*:[[:space:]]*"0\.30\.4"'
  '"plain-crypto-js"[[:space:]]*:[[:space:]]*"4\.2\.1"'
  'sfrclak\.com'
  '142\.11\.206\.73'
  'com\.apple\.act\.mond'
  '/tmp/ld\.py'
  '6202033\.vbs'
  '6202033\.ps1'
)

include_glob='**/*.{txt,md,yml,yaml,json,lock,toml,cfg,ini,sh,py,js,ts,xml}'
exclude_glob='**/{.git,.venv,venv,node_modules,dist,build,__pycache__,.pytest_cache}/**'

matches=""
for pattern in "${blocked_patterns[@]}"; do
  hit=$(rg -n --no-heading --pcre2 "$pattern" -g "$include_glob" -g "!$exclude_glob" . || true)
  if [[ -n "$hit" ]]; then
    matches+=$'\n'"$hit"
  fi
done

if [[ -n "$matches" ]]; then
  echo "[security] Supply-chain IOC check failed:"
  echo "$matches" | sed '/^$/d' | sort -u
  exit 1
fi

echo "[security] Supply-chain IOC check passed."
