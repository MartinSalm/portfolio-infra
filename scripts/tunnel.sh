#!/usr/bin/env bash
# Opens an SSH tunnel so that kubectl's "portfolio" context reaches the server's Kubernetes API,
# which stays closed to the internet. Leave it running; Ctrl+C closes it.
set -euo pipefail
cd "$(dirname "$0")/../terraform"
server_ip="$(terraform output -raw ipv4_address)"
echo "Tunnel to $server_ip open on 127.0.0.1:16443. Use: kubectl --context portfolio ..."
exec ssh -N -o ExitOnForwardFailure=yes -L 16443:127.0.0.1:6443 "root@$server_ip"
