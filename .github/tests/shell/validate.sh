#!/usr/bin/env bash
set -euo pipefail
umask 077

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
MODULE_DIR="$(cd "$TEST_DIR/../../.." && pwd -P)"
TEMP_DIR="$(mktemp -d)"

trap 'rm -rf "$TEMP_DIR"' EXIT

for tool in terraform bash shellcheck jq base64; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: Required tool '$tool' not found" >&2
    exit 1
  fi
done

echo "=== Rendering Terraform templates ==="

printf '%s\n' 'jsonencode(local.encoded_scripts)' |
  terraform -chdir="$TEST_DIR" console |
  jq -er 'fromjson' > "$TEMP_DIR/scripts.json"

jq -e 'type == "object" and length > 0' \
  "$TEMP_DIR/scripts.json" >/dev/null

jq -r 'keys[]' "$TEMP_DIR/scripts.json" | tr -d '\r' > "$TEMP_DIR/names"

while IFS= read -r name; do
  jq -er --arg name "$name" '.[$name]' \
    "$TEMP_DIR/scripts.json" |
    tr -d '\r\n' |
    base64 -d > "$TEMP_DIR/$name"

  if [[ ! -s "$TEMP_DIR/$name" ]]; then
    echo "ERROR: Empty rendered script: $name" >&2
    exit 1
  fi

  echo "Rendered: $name"
done < "$TEMP_DIR/names"

FAILED=0
CHECKED=0

check_script() {
  local script="$1"

  echo "Checking: $(basename "$script")"

  CHECKED=$((CHECKED + 1))

  if bash -n "$script" &&
     shellcheck --shell=bash -x -P "$MODULE_DIR" "$script"; then
    echo "PASS"
  else
    echo "FAIL"
    FAILED=$((FAILED + 1))
  fi
}

echo
echo "=== Checking standalone Bash scripts ==="

for script in "$MODULE_DIR"/scripts/*.sh; do
  check_script "$script"
done

echo
echo "=== Checking rendered Terraform templates ==="

for script in "$TEMP_DIR"/*.sh; do
  check_script "$script"
done

echo
echo "=== Validation summary ==="
echo "Checked: $CHECKED"
echo "Passed:  $((CHECKED - FAILED))"
echo "Failed:  $FAILED"

if (( FAILED != 0 )); then
  exit 1
fi

echo "SUCCESS: All shell scripts passed validation"
