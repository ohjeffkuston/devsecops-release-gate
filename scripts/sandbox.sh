#!/usr/bin/env bash
set -euo pipefail
image=${1:?required}
[[ "$image" =~ ^release-gate:[a-f0-9]{16}$ ]]
tmp=$(mktemp -d)
name="release-gate-${image#*:}"
pf=""
cleanup() {
  rc=$?
  trap - EXIT
  [[ -z "$pf" ]] || kill "$pf" 2>/dev/null || true
  if ! kind delete cluster --name "$name" --kubeconfig "$tmp/kubeconfig"; then
    echo "Cleanup failed for $name; inspect that cluster before retrying." >&2
    rc=1
  fi
  rm -rf "$tmp"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
kind create cluster --name "$name" --image kindest/node:v1.36.1@sha256:3489c7674813ba5d8b1a9977baea8a6e553784dab7b84759d1014dbd78f7ebd5 --kubeconfig "$tmp/kubeconfig" --wait 120s
kind load docker-image "$image" --name "$name"
k=(kubectl --kubeconfig "$tmp/kubeconfig" --context "kind-$name")
sed "s|IMAGE_PLACEHOLDER|$image|" k8s/demo.yaml | "${k[@]}" apply -f -
"${k[@]}" rollout status deployment/release-demo --timeout=90s
"${k[@]}" port-forward --address 127.0.0.1 svc/release-demo :8080 >"$tmp/port" 2>&1 &
pf=$!
for _ in {1..30}; do
  port=$(sed -n 's/.*127\.0\.0\.1:\([0-9]*\) .*/\1/p' "$tmp/port" | head -1)
  if [[ -n "$port" ]]; then
    [[ "$(curl --fail --silent --show-error --max-time 3 "http://127.0.0.1:$port/readyz")" == ready ]]
    echo 'Sandbox smoke test passed.'
    exit 0
  fi
  sleep 1
done
exit 1
