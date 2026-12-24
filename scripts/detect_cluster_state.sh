#!/usr/bin/env bash

detect_cluster_state() {
    local timeout_seconds="${CLUSTER_DETECTION_TIMEOUT:-300}"
    local retry_interval=10
    local deadline=$((SECONDS + timeout_seconds))
    local started_at=$SECONDS

    local node members files
    local initialized unknown remaining request_timeout
    local attempt=0 sleep_time elapsed
    local error_dir

    if [[ "$#" -eq 0 ]]; then
        echo "ERROR: No control-plane nodes provided" >&2
        echo "UNKNOWN"
        return 1
    fi

    if ! error_dir="$(mktemp -d)"; then
        echo "ERROR: Cannot create temporary directory" >&2
        echo "UNKNOWN"
        return 1
    fi

    echo "Detecting cluster state..." >&2

    while true; do
        initialized=0
        unknown=0
        attempt=$((attempt + 1))

        for node in "$@"; do
            remaining=$((deadline - SECONDS))

            if (( remaining <= 0 )); then
                unknown=1
                break
            fi

            request_timeout=$((remaining < 15 ? remaining : 15))

            if ! members=$(timeout "${request_timeout}s" talosctl \
                --nodes "$node" \
                --endpoints "$node" \
                get etcdmembers -o json \
                2>"$error_dir/$node-members.log"); then

                unknown=1
                continue
            fi

            if [[ -n "$members" ]]; then
                initialized=1
            fi

            remaining=$((deadline - SECONDS))

            if (( remaining <= 0 )); then
                unknown=1
                break
            fi

            request_timeout=$((remaining < 15 ? remaining : 15))

            if ! files=$(MSYS2_ARG_CONV_EXCL="*" \
                timeout "${request_timeout}s" talosctl \
                --nodes "$node" \
                --endpoints "$node" \
                ls /var/lib/etcd \
                2>"$error_dir/$node-files.log"); then

                unknown=1
                continue
            fi

            if grep -qx 'member' <<< "$files"; then
                initialized=1

            elif [[ "$files" == "." ]]; then
                :

            else
                printf 'Unexpected etcd directory content on %s:\n%s\n' \
                    "$node" "$files" >> "$error_dir/$node-files.log"
                unknown=1
            fi
        done

        if [[ "$initialized" -eq 1 ]]; then
            rm -rf "$error_dir"
            elapsed=$((SECONDS - started_at))
            echo "Cluster state detected: INITIALIZED (${elapsed}s)" >&2
            echo "INITIALIZED"
            return 0
        fi

        if [[ "$unknown" -eq 0 ]]; then
            rm -rf "$error_dir"
            elapsed=$((SECONDS - started_at))
            echo "Cluster state detected: NEW (${elapsed}s)" >&2
            echo "NEW"
            return 0
        fi

        remaining=$((deadline - SECONDS))

        if (( remaining <= 0 )); then
            echo "ERROR: Cluster state detection timed out" >&2

            for node in "$error_dir"/*.log; do
                if [[ -s "$node" ]]; then
                    echo "=== $(basename "$node") ===" >&2
                    cat "$node" >&2
                fi
            done

            rm -rf "$error_dir"
            echo "UNKNOWN"
            return 1
        fi

        sleep_time=$((remaining < retry_interval ? remaining : retry_interval))

        if (( attempt == 1 || attempt % 6 == 0 )); then
            elapsed=$((SECONDS - started_at))
            echo "Waiting for cluster state detection (${elapsed}s elapsed)..." >&2
        fi

        sleep "$sleep_time"
    done
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    detect_cluster_state "$@"
fi
