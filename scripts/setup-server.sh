#!/usr/bin/env bash
# Run after `terraform apply`, and again for each site's CI key: ./scripts/setup-server.sh <ci-key.pub>
# Turns off SSH passwords, and lets the CI key open a tunnel to the Kubernetes API, with no shell.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <public key file of a CI deploy key>" >&2
  exit 1
fi

public_key="$(cat "$1")"
cd "$(dirname "$0")/../terraform"
server_ip="$(terraform output -raw ipv4_address)"

# ssh joins its arguments into one command line on the server: %q keeps the key in one piece.
ssh "root@$server_ip" "bash -s -- $(printf '%q' "$public_key")" <<'REMOTE'
set -euo pipefail
public_key="$1"

echo "PasswordAuthentication no" > /etc/ssh/sshd_config.d/10-no-passwords.conf

if ! id tunnel >/dev/null 2>&1; then
  useradd --create-home --shell /usr/sbin/nologin tunnel
fi
install -d -m 700 -o tunnel -g tunnel /home/tunnel/.ssh
authorized_keys=/home/tunnel/.ssh/authorized_keys
key_line="restrict,port-forwarding,permitopen=\"127.0.0.1:6443\",command=\"/usr/sbin/nologin\" $public_key"
touch "$authorized_keys"
if ! grep -qxF "$key_line" "$authorized_keys"; then
  echo "$key_line" >> "$authorized_keys"
fi
chown tunnel:tunnel "$authorized_keys"
chmod 600 "$authorized_keys"

sshd -t
systemctl reload ssh
REMOTE
