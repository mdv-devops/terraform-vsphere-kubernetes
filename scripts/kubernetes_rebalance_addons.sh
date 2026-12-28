#!/usr/bin/env bash
set -euo pipefail
umask 077

LOG_FILE="$PWD/kubernetes-rebalance-addons.log"
exec > "$LOG_FILE" 2>&1
chmod 600 "$LOG_FILE"
LOG_STARTED_AT=$SECONDS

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

chmod 600 "$TEMP_DIR/kubeconfig" "$TEMP_DIR/talosconfig"

unset KUBECONFIG_CONTENT TALOSCONFIG_CONTENT

if command -v cygpath >/dev/null 2>&1; then
  KUBECONFIG=$(cygpath -w "$TEMP_DIR/kubeconfig")
  TALOSCONFIG=$(cygpath -w "$TEMP_DIR/talosconfig")
else
  KUBECONFIG="$TEMP_DIR/kubeconfig"
  TALOSCONFIG="$TEMP_DIR/talosconfig"
fi

export KUBECONFIG TALOSCONFIG

run_checked() {
  local rc

  if "$@" > "$TEMP_DIR/command.log" 2>&1; then
    return 0
  else
    rc=$?
    cat "$TEMP_DIR/command.log" >&2
    return "$rc"
  fi
}

wait_nodes() {
  local node
  local -a resources=()

  for node in $EXPECTED_NODES; do
    resources+=("node/$node")
  done

  if (( ${#resources[@]} == 0 )); then
    echo "ERROR: No expected nodes provided" >&2
    return 1
  fi

  echo "Checking readiness of ${#resources[@]} nodes..."

  run_checked kubectl wait \
    --for=condition=Ready \
    "${resources[@]}" \
    --timeout=600s || return $?

  echo "All ${#resources[@]} expected nodes: Ready"
}

echo '=== Initial Deployment rebalance ==='

wait_nodes

kubectl --request-timeout=30s get deployments -A -o json > "$TEMP_DIR/deployments.json"

jq -r '.items[] | select((.spec.replicas // 1) >= 2) | [.metadata.namespace, .metadata.name] | @tsv' "$TEMP_DIR/deployments.json" | tr -d '\r' > "$TEMP_DIR/targets"

REBALANCED=0

while IFS=$'\t' read -r namespace deployment; do
  [[ -n "$namespace" && -n "$deployment" ]] || continue

  started_at=$SECONDS

  echo "Rebalancing $namespace/$deployment..."

  run_checked kubectl -n "$namespace" rollout status "deployment/$deployment" --timeout="$ROLLOUT_TIMEOUT"

  run_checked kubectl -n "$namespace" rollout restart "deployment/$deployment" --request-timeout=30s

  run_checked kubectl -n "$namespace" rollout status "deployment/$deployment" --timeout="$ROLLOUT_TIMEOUT"

  elapsed=$((SECONDS - started_at))

  printf 'SUCCESS: %s/%s rollout completed (%dm%02ds)\n' \
    "$namespace" "$deployment" \
    "$((elapsed / 60))" "$((elapsed % 60))"

  REBALANCED=$((REBALANCED + 1))

done < "$TEMP_DIR/targets"

echo "Deployments rebalanced: $REBALANCED"

echo 'Checking Pod API...'

run_checked kubectl --request-timeout=30s get pods -A -o wide

echo 'Pod API: OK'

echo '=== Final Node readiness ==='

wait_nodes

echo '=== Final Talos health check ==='

health_args=(--control-plane-nodes "$CONTROL_PLANE_IPS")

if [[ -n "$WORKER_IPS" ]]; then
  health_args+=(--worker-nodes "$WORKER_IPS")
fi

run_checked talosctl --endpoints "$ENDPOINT" --nodes "$ENDPOINT" health --wait-timeout 10m "${health_args[@]}"

echo 'Cluster health: OK'

echo 'SUCCESS: Initial Deployment rebalance completed'

printf 'Duration: %dm%02ds\n' "$(((SECONDS - LOG_STARTED_AT) / 60))" "$(((SECONDS - LOG_STARTED_AT) % 60))"
