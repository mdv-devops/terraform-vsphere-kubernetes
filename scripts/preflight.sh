#!/usr/bin/env bash

set -euo pipefail

errors=0

fail() {
    printf 'ERROR: %s\n' "$*" >&2
    errors=1
}

for tool in bash talosctl kubectl jq timeout base64 sort; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        fail "Required dependency '$tool' not found in PATH."
    fi
done

if (( errors != 0 )); then
    exit 1
fi

if ! timeout 5s bash -c 'exit 0' >/dev/null 2>&1; then
    fail "'timeout' is not working correctly."
fi

if [[ "$(printf '%s' 'dGVzdA==' | base64 -d 2>/dev/null)" != "test" ]]; then
    fail "'base64' must support the -d option."
fi

if [[ "$(printf '%s\n' 1.10.0 1.2.0 | sort -V 2>/dev/null)" != $'1.2.0\n1.10.0' ]]; then
    fail "'sort' must support version sorting (-V)."
fi

if (( errors != 0 )); then
    exit 1
fi

printf '{"status":"ok"}\n'