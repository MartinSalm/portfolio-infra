#!/usr/bin/env bash
# Opens Argo CD's web page: SSH tunnel to the Kubernetes API, then a port-forward to Argo CD.
# Prints the admin password. Ctrl+C closes both.
set -euo pipefail
cd "$(dirname "$0")"

local_port="${1:-9443}"
kubectl_portfolio=(kubectl --context portfolio)

tunnel_pid=""
if "${kubectl_portfolio[@]}" get --raw /readyz >/dev/null 2>&1; then
  echo "Tunnel already open."
else
  ./tunnel.sh &
  tunnel_pid=$!
  trap 'kill "$tunnel_pid" 2>/dev/null' EXIT
  for attempt in $(seq 1 60); do
    if "${kubectl_portfolio[@]}" get --raw /readyz >/dev/null 2>&1; then
      break
    fi
    if ! kill -0 "$tunnel_pid" 2>/dev/null; then
      echo "The tunnel failed to open." >&2
      exit 1
    fi
    sleep 1
  done
  if ! "${kubectl_portfolio[@]}" get --raw /readyz >/dev/null 2>&1; then
    echo "The Kubernetes API doesn't answer through the tunnel." >&2
    exit 1
  fi
fi

admin_password="$("${kubectl_portfolio[@]}" -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
echo
echo "Argo CD: https://localhost:$local_port"
echo "User: admin   Password: $admin_password"
echo "Ctrl+C to close."
echo
"${kubectl_portfolio[@]}" -n argocd port-forward svc/argocd-server "$local_port:443"
