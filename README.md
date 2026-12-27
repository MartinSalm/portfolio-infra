# Portfolio infrastructure

One Hetzner server, created with Terraform, running [k3s](https://k3s.io). It hosts all my portfolio sites, each in its own Kubernetes namespace, behind one shared entry point with HTTPS.

The sites keep their own manifests in their own repositories. This repository only holds what they share.

| Folder | Content |
|---|---|
| [terraform/](terraform/) | The server, its SSH key and its firewall (22, 80, 443 only). cloud-init installs k3s on the first boot |
| [cluster/](cluster/) | What runs once for all sites: Traefik settings, cert-manager, Let's Encrypt issuers, the shared Gateway |
| [scripts/](scripts/) | `tunnel.sh`: the SSH tunnel to the Kubernetes API, which stays closed to the internet |

## Create the server

Needs Terraform and a Hetzner Cloud API token. The server is billed by the hour, up to a monthly cap.

```bash
cd terraform
read -rs HCLOUD_TOKEN && export HCLOUD_TOKEN   # paste the token, never write it in a file
terraform init
terraform apply
```

## Use kubectl from the PC

Copy `/etc/rancher/k3s/k3s.yaml` from the server, rename its cluster, user and context to `portfolio`, point it at `https://127.0.0.1:16443`, and merge it into `~/.kube/config`. It holds admin credentials: never commit it.

```bash
./scripts/tunnel.sh                         # leave it open
kubectl --context portfolio get nodes      # in another terminal
```

Always name the context: `kubectl` without it runs on the current one, which may be another cluster.

## Set up the shared parts

```bash
kubectl --context portfolio apply -f cluster/traefik-config.yaml
kubectl --context portfolio apply --server-side -k cluster/cert-manager
kubectl --context portfolio -n cert-manager wait --for=condition=Available deploy --all --timeout=3m
kubectl --context portfolio apply -f cluster/issuers.yaml -f cluster/gateway.yaml
```

A site joins by adding an HTTPRoute that points at the Gateway `portfolio` in the namespace `gateway`, and an HTTPS listener with its host name in [cluster/gateway.yaml](cluster/gateway.yaml). cert-manager then gets its certificate from Let's Encrypt, once the site's DNS points to the server. Try `letsencrypt-staging` first: the real issuer limits failed attempts.
