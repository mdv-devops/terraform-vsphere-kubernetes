#!/usr/bin/env bash

detect_cluster_state() {
    local timeout_seconds="${CLUSTER_DETECTION_TIMEOUT:-300}"
    local retry_interval=10
    local deadline=$((SECONDS + timeout_seconds))

    local node members files
    local initialized unknown remaining request_timeout

    if [[ "$#" -eq 0 ]]; then
        echo "ERROR: No control-plane nodes provided" >&2
        echo "UNKNOWN"
        return 1
    fi

    while true; do
        initialized=0
        unknown=0

        for node in "$@"; do
            remaining=$((deadline - SECONDS))

            if (( remaining <= 0 )); then
                unknown=1
                break
            fi

            request_timeout=$((remaining < 15 ? remaining : 15))

            echo "Checking control-plane: $node" >&2

            if ! members=$(timeout "${request_timeout}s" talosctl \
                --nodes "$node" \
                --endpoints "$node" \
                get etcdmembers -o json); then

                echo "Cannot query etcdmembers on $node" >&2
                unknown=1
                continue
            fi

            if [[ -n "$members" ]]; then
                echo "Etcd membership found on $node" >&2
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
                ls /var/lib/etcd); then

                echo "Cannot inspect etcd directory on $node" >&2
                unknown=1
                continue
            fi

            if grep -qx 'member' <<< "$files"; then
                echo "Persistent etcd data found on $node" >&2
                initialized=1

            elif [[ "$files" == "." ]]; then
                echo "Etcd directory is empty on $node" >&2

            else
                echo "Unexpected etcd directory content on $node" >&2
                unknown=1
            fi
        done

        if [[ "$initialized" -eq 1 ]]; then
            echo "INITIALIZED"
            return 0
        fi

        if [[ "$unknown" -eq 0 ]]; then
            echo "NEW"
            return 0
        fi

        remaining=$((deadline - SECONDS))

        if (( remaining <= 0 )); then
            echo "Cluster state detection timed out" >&2
            echo "UNKNOWN"
            return 1
        fi

        local sleep_time=$((remaining < retry_interval ? remaining : retry_interval))

        echo "Retrying in ${sleep_time}s..." >&2
        sleep "$sleep_time"
    done
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    detect_cluster_state "$@"
fi