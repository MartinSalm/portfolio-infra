# Portfolio infrastructure

One Hetzner server, created with Terraform, running [k3s](https://k3s.io). It hosts all my portfolio sites, each in its own Kubernetes namespace, behind one shared entry point with HTTPS.

The sites keep their own manifests in their own repositories. This repository only holds what they share.

| Folder | Content |
|---|---|
| [terraform/](terraform/) | The server, its SSH key and its firewall (22, 80, 443 only). cloud-init installs k3s on the first boot |
| [cluster/](cluster/) | What runs once for all sites: Traefik settings, cert-manager, Let's Encrypt issuers, the shared Gateway, Argo CD, the shared PostgreSQL |
| [scripts/](scripts/) | `tunnel.sh`: the SSH tunnel to the Kubernetes API, which stays closed to the internet. `setup-server.sh`: turns off SSH passwords and adds a site's CI key. `argocd.sh`: opens Argo CD's web page. `add-database.sh`: adds a game's database to the shared PostgreSQL |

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
kubectl --context portfolio apply -f cluster/issuers.yaml -f cluster/gateway.yaml -f cluster/helvetigames.yaml
kubectl --context portfolio apply --server-side --force-conflicts -k cluster/argocd
kubectl --context portfolio create namespace databases
kubectl --context portfolio -n databases create secret generic postgres-admin --from-literal=password="$(openssl rand -base64 24)"
kubectl --context portfolio apply -f cluster/postgres.yaml
```

The shared PostgreSQL holds one database per game. `./scripts/add-database.sh <name> <namespace>` creates the game's user and database, closes it to the other users (PostgreSQL lets any user connect to any database by default), and puts the password in the Secret `database` of the game's namespace. The game then connects to `jdbc:postgresql://postgres.databases:5432/<name>`: from another namespace, a Service is reached as `<service>.<namespace>`. Namespaces don't block network traffic: the password is what keeps a game out of another's data.

[Argo CD](https://argo-cd.readthedocs.io) deploys the sites: it runs in the cluster, watches each site's Git repository and applies what changed (GitOps). Its GitHub login, notifications and app templates are turned off to save memory: about 140 MiB left. Its web page is not exposed to the internet. `./scripts/argocd.sh` opens it: tunnel, port-forward and password in one command. By hand:

```bash
kubectl --context portfolio -n argocd port-forward svc/argocd-server 8443:443   # then https://localhost:8443
kubectl --context portfolio -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo   # user: admin
```

## Add a site

1. In [cluster/sites/](cluster/sites/), a file per site: its namespace, and a `deployer` account that can only deploy inside it. Apply it.
2. Give the site's CI its own SSH key: `ssh-keygen -t ed25519 -N "" -f ci-key`, then `./scripts/setup-server.sh ci-key.pub`. That key can only open a tunnel to the Kubernetes API: no shell, no other port.
3. Store the private key and the `deployer` token as the site's GitHub secrets, then delete them from the PC.

With Argo CD, instead of steps 2 and 3: put an Argo CD `Application` in the site's file, pointing at the folder of its repository to deploy, as in [swiss-time-guess.yaml](cluster/sites/swiss-time-guess.yaml). The site's CI then only commits the new image tag, and needs no access to the server.

A site is reachable by adding an HTTPRoute that points at the Gateway `portfolio` in the namespace `gateway`, and an HTTPS listener with its host name in [cluster/gateway.yaml](cluster/gateway.yaml). cert-manager then gets its certificate from Let's Encrypt, once the site's DNS points to the server. Try `letsencrypt-staging` first: the real issuer limits failed attempts.

## Memory, and the plan for more games

The server has 3.7 GiB and no swap. Measured on 2026-12-29 (`free -h`, `ps -eo rss,comm --sort=-rss` on the server, `kubectl top pods -A`):

| What | Memory |
|---|---|
| k3s itself (API server, scheduler, kubelet, its database) | ~1.2 GiB, mostly fixed |
| containerd, system logs | ~270 MiB |
| Argo CD, Traefik, cert-manager, metrics-server | ~400 MiB |
| One Spring Boot backend copy | ~180–200 MiB |
| One PostgreSQL | ~50–130 MiB |
| **Available** (what new pods can use) | **~1 GiB** |

The figure to watch is `available` in `free -h`: `kubectl top pods` only counts containers, not k3s.

Goal: about 4 games and Rent vs Buy on this server, without a bigger one. Each game costs memory through its backend and its database, so:

- **One backend copy per game online.** Updates still don't interrupt it (the new copy starts before the old one stops); a crash means about a minute down.
- **One shared PostgreSQL** for all games, with a database and a user per game, so no game can read another's data. One server instead of one per game saves ~80–130 MiB per game.
- Later, if needed: lighter JVM settings, then native backends (GraalVM, ~60 MiB instead of ~190). A bigger server (CAX21, 8 GB) stays the fallback, one line of Terraform.

Steps, in order:

- [x] 1. The shared PostgreSQL, in this repository.
- [x] 2. [helvetigames.ch](https://helvetigames.ch): a second game, Chronology (put 5 Swiss events in order), at `/chronology/`, using the shared PostgreSQL from the start.
- [x] 3. Move Swiss Time Guess to the shared PostgreSQL (`pg_dump`, restore, switch, check, then delete its own).
- [x] 4. A home page for helvetigames.ch, linking every game, with an overview of the platform and the decisions behind it: [MartinSalm/helvetigames](https://github.com/MartinSalm/helvetigames).
- [ ] 5. A third game, Lutte suisse (a live Swiss wrestling fight), at `/lutte-suisse/`: static, served by nginx, no backend or database, about 16 MiB: [MartinSalm/lutte-suisse](https://github.com/MartinSalm/lutte-suisse).
