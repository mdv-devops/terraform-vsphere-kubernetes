#!/usr/bin/env bash
set -euo pipefail
umask 077

LOG_FILE="$PWD/kubernetes-rebalance-addons.log"
exec > "$LOG_FILE" 2>&1

TEMP_DIR=$(mktemp -d)

trap 'rc=$?; rm -rf "$TEMP_DIR"; if (( rc != 0 )); then echo "ERROR: Rebalance failed (exit $rc); inspect $LOG_FILE"; fi' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for tool in kubectl talosctl jq; do
  command -v "$tool" >/dev/null || {
    echo "ERROR: $tool not found"
    exit 1
  }
done

printf '%s' "$KUBECONFIG_CONTENT" > "$TEMP_DIR/kubeconfig"
printf '%s' "$TALOSCONFIG_CONTENT" > "$TEMP_DIR/talosconfig"

unset KUBECONFIG_CONTENT TALOSCONFIG_CONTENT

if command -v cygpath >/dev/null 2>&1; then
  export KUBECONFIG=$(cygpath -w "$TEMP_DIR/kubeconfig")
  export TALOSCONFIG=$(cygpath -w "$TEMP_DIR/talosconfig")
else
  export KUBECONFIG="$TEMP_DIR/kubeconfig"
  export TALOSCONFIG="$TEMP_DIR/talosconfig"
fi

wait_nodes() {
  local node
  local -a resources=()

  for node in $EXPECTED_NODES; do
    resources+=("node/$node")
  done

  (( ${#resources[@]} > 0 ))

  kubectl wait --for=condition=Ready "${resources[@]}" --timeout=600s
}

echo '=== Initial Deployment rebalance ==='

wait_nodes

kubectl --request-timeout=30s get deployments -A -o json > "$TEMP_DIR/deployments.json"

jq -r '.items[] | select((.spec.replicas // 1) >= 2) | [.metadata.namespace, .metadata.name] | @tsv' "$TEMP_DIR/deployments.json" | tr -d '\r' > "$TEMP_DIR/targets"

while IFS=$'\t' read -r namespace deployment; do
  [[ -n "$namespace" && -n "$deployment" ]] || continue

  echo "=== $namespace/$deployment ==="

  kubectl -n "$namespace" rollout status "deployment/$deployment" --timeout="$ROLLOUT_TIMEOUT"

  kubectl -n "$namespace" rollout restart "deployment/$deployment" --request-timeout=30s

  kubectl -n "$namespace" rollout status "deployment/$deployment" --timeout="$ROLLOUT_TIMEOUT"

done < "$TEMP_DIR/targets"

echo '=== Final Pod distribution ==='

kubectl --request-timeout=30s get pods -A -o wide

echo '=== Final Node readiness ==='

wait_nodes

echo '=== Final Talos health check ==='

health_args=(--control-plane-nodes "$CONTROL_PLANE_IPS")

if [[ -n "$WORKER_IPS" ]]; then
  health_args+=(--worker-nodes "$WORKER_IPS")
fi

talosctl --endpoints "$ENDPOINT" --nodes "$ENDPOINT" health --wait-timeout 10m "${health_args[@]}"

echo 'SUCCESS: Initial Deployment rebalance completed'