# Wisecow DevOps Architecture

## System Overview

The Wisecow DevOps solution separates **Cloud CI** (GitHub Actions + GHCR) from **Local Pull-Based CD** (`systemd` user timer + `scripts/deploy.sh` + Minikube), exposes the workload behind **Traefik Ingress with TLS termination**, and monitors host and endpoint health with Python 3 scripts.

```mermaid
flowchart LR
    Dev["Developer Push to main"] --> GHA["GitHub Actions CI (ubuntu-latest)"]
    GHA -->|"1. bash -n & docker build"| Test["Ephemeral Container HTTP Test"]
    Test -->|"2. Push tagged with GITHUB_SHA"| GHCR["Private GHCR Registry (ghcr.io/akashranjan15/wisecow)"]

    Timer["systemd User Timer (wisecow-deploy.timer)"] -->|"Every 60s"| Service["wisecow-deploy.service -> scripts/deploy.sh"]
    Service -->|"git ls-remote origin main"| GitHub["GitHub Repo (Remote SHA)"]
    Service -->|"docker manifest inspect"| GHCR
    Service -->|"minikube kubectl set image & rollout status"| Deploy["Kubernetes Deployment (wisecow, 2 replicas)"]

    Client["Client (curl --cacert / Browser)"] -->|"HTTPS :443 (TLSv1.3, wisecow.test)"| Traefik["Traefik Ingress Controller (TLS Termination)"]
    Traefik -->|"HTTP :80"| Svc["ClusterIP Service (wisecow-service)"]
    Svc -->|"HTTP :4499"| Pod1["Pod wisecow-1 (UID 10001)"]
    Svc -->|"HTTP :4499"| Pod2["Pod wisecow-2 (UID 10001)"]

    Deploy -.->|"imagePullSecrets: ghcr-secret"| GHCR
    Traefik -.->|"TLS Secret: wisecow-tls"| Secret["k8s Secret (wisecow-tls)"]

    SysMon["system_health_monitor.py"] -->|"/proc/stat, /proc/meminfo, /, /proc"| Host["Ubuntu Host Metrics & system_health.log"]
    AppMon["application_health_checker.py"] -->|"HTTP/HTTPS Health Probes"| Traefik
```

## Key Architectural Decisions

1. **Bootstrap Manifest vs. Live Image Updates**:
   - `k8s/deployment.yaml` defines the baseline Deployment spec (2 replicas, `ghcr-secret`, container port `4499`) with a bootstrap image tag (`3e130cee87006bec8b4213a381c8d1c3d0d92ad3`).
   - Live releases are rolled out by `scripts/deploy.sh` using `minikube kubectl -- set image deployment/wisecow wisecow=ghcr.io/akashranjan15/wisecow:<COMMIT_SHA>`, referencing commit-SHA-tagged images without rewriting Git manifests on every push.

2. **Pull-Based Continuous Deployment (No Inbound Cluster Access Required)**:
   - GitHub Actions never connects directly to the local Minikube cluster.
   - Instead, `wisecow-deploy.timer` invokes `wisecow-deploy.service` (`scripts/deploy.sh`) locally.
   - `scripts/deploy.sh` uses `flock` (`~/.wisecow-deploy.lock`) to prevent overlapping runs, skips previously failed SHAs recorded in `~/.wisecow-failed-release`, verifies image availability in GHCR, waits for rollout completion (120s timeout), and restores the previous image if rollout fails.

3. **TLS Termination at Traefik**:
   - External HTTPS traffic for `wisecow.test` terminates at the Traefik Ingress Controller (`wisecow-ingress`, `IngressClass: traefik`) using the `wisecow-tls` Kubernetes Secret (`kubernetes.io/tls`).
   - Traefik forwards plain HTTP traffic internally to `wisecow-service` (`ClusterIP` port `80` -> Pod targetPort `4499`).

4. **Non-Root Container Runtime & Concurrent Socket Handling**:
   - The Docker image (`debian:bookworm-slim`) creates UID/GID `10001` (`wisecow`) and runs `./wisecow.sh` as `USER wisecow`, avoiding root privileges inside pods.
   - `wisecow.sh` uses `socat` (`TCP-LISTEN:4499,reuseaddr,fork,backlog=64`) invoking `./wisecow.sh --handle` per connection, eliminating the single-shot `nc -lN` listening gap and FIFO partial-write race, escaping `&`, `<`, and `>` in HTML output, and sending a single atomic HTTP/1.1 response.
   - `k8s/deployment.yaml` defines HTTP `readinessProbe` and `livenessProbe` on port `4499` (`/`).

5. **Observability & Health Checks**:
   - `scripts/system_health_monitor.py` reads Linux `/proc/stat`, `/proc/meminfo`, `shutil.disk_usage("/")`, and `/proc` PID entries to alert and log warnings when thresholds (80% CPU/Memory/Disk, 500 processes) are exceeded.
   - `scripts/application_health_checker.py` probes HTTP/HTTPS URLs every 10 seconds with a 5-second timeout, supports custom CA certificates via `--cacert`, classifies status codes (`2xx` UP vs non-`2xx`/errors DOWN), measures latency in milliseconds, and logs transitions to `scripts/application_health.log`.
