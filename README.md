# AccuKnox DevOps Trainee Practical Assessment — Wisecow

A production-minded, containerised deployment and automation suite for the **Wisecow** web server on Kubernetes (Minikube), featuring non-root Docker packaging, GitHub Actions CI publishing to a private GitHub Container Registry (GHCR), pull-based Continuous Deployment via `systemd`, TLS termination through Traefik Ingress, and Python 3 host & application health monitoring.

---

## 1. Overview & Assessment Requirements

This repository implements and independently validates the AccuKnox DevOps Trainee Practical Assessment objectives:

1. **Containerization (`Dockerfile`):** Package `wisecow.sh` with `fortune-mod` and `cowsay` into a lightweight non-root Docker image exposing port `4499`.
2. **Kubernetes Deployment (`k8s/`):** Deploy Wisecow in a dedicated `wisecow` namespace with 2 replicas, a `ClusterIP` Service, and private GHCR image pull credentials.
3. **CI Pipeline (`.github/workflows/ci.yml`):** Automatically validate syntax, build and test the Docker image, and publish commit-SHA-tagged images to private GHCR on pushes to `main`.
4. **Pull-Based Continuous Deployment (`scripts/deploy.sh`, `systemd/`):** Automatically detect new remote `main` commits, verify GHCR image availability, roll out updates to Minikube with `flock` locking, and support rollback/failed-release tracking.
5. **TLS Challenge Goal (`k8s/ingress.yaml`):** Terminate HTTPS (`TLSv1.3`) for `wisecow.test` at the Traefik Ingress Controller using a Kubernetes `tls` Secret.
6. **Health Monitoring (`scripts/`):** Monitor Linux system metrics (`system_health_monitor.py`) and HTTP/HTTPS application uptime & latency (`application_health_checker.py`).

---

## 2. Technologies Used

| Layer | Technology |
| :--- | :--- |
| **Application** | Bash (`wisecow.sh`), `fortune-mod`, `fortunes-min`, `cowsay`, `socat` |
| **Containerization** | Docker (`debian:bookworm-slim`, non-root UID/GID `10001`) |
| **Orchestration** | Kubernetes `v1.37.0` on Minikube `v1.39.0` (Docker driver) |
| **Ingress & TLS** | Traefik Ingress Controller (`IngressClass: traefik`), OpenSSL `3.5.5` |
| **CI & Registry** | GitHub Actions (`ubuntu-latest`), GitHub Container Registry (`ghcr.io`) |
| **CD Automation** | Bash (`set -euo pipefail`, `flock`), user-level `systemd` service & timer |
| **Monitoring** | Python `3.14.4` (standard library only: `urllib`, `ssl`, `logging`, `/proc`) |

---

## 3. Architecture Diagram

```mermaid
flowchart LR
    Dev["Developer Push to main"] --> GHA["GitHub Actions CI (ubuntu-latest)"]
    GHA -->|"bash -n, docker build, curl test"| GHCR["Private GHCR (ghcr.io/akashranjan15/wisecow)"]

    Timer["systemd User Timer (60s)"] -->|"Triggers"| CD["scripts/deploy.sh (flock + git ls-remote)"]
    CD -->|"docker manifest inspect"| GHCR
    CD -->|"minikube kubectl set image"| K8s["Wisecow Deployment (2 Replicas)"]

    Client["Client (curl --cacert)"] -->|"HTTPS :443 (TLSv1.3, wisecow.test)"| Traefik["Traefik Ingress (TLS Termination)"]
    Traefik -->|"HTTP :80"| Svc["ClusterIP Service (wisecow-service)"]
    Svc -->|"HTTP :4499"| Pods["Wisecow Pods (UID 10001)"]

    SysMon["system_health_monitor.py"] -->|"/proc/stat, /proc/meminfo, /"| SysLog["scripts/system_health.log"]
    AppMon["application_health_checker.py"] -->|"HTTP/HTTPS Probes"| Traefik
```

> See [docs/architecture.md](docs/architecture.md) for detailed component notes.

---

## 4. Repository Structure

```text
accuknox-devops-assessment/
├── .github/workflows/ci.yml              # GitHub Actions CI pipeline
├── k8s/
│   ├── namespace.yaml                    # 'wisecow' Namespace
│   ├── deployment.yaml                   # 2-replica Deployment (bootstrap image + ghcr-secret)
│   ├── service.yaml                      # ClusterIP Service (port 80 -> 4499)
│   └── ingress.yaml                      # Traefik HTTPS Ingress (wisecow.test)
├── scripts/
│   ├── deploy.sh                         # Pull-based CD script with lock & rollback logic
│   ├── system_health_monitor.py          # Host CPU/Memory/Disk/Process monitor
│   └── application_health_checker.py     # HTTP/HTTPS endpoint health & latency checker
├── systemd/
│   ├── wisecow-deploy.service            # User systemd oneshot service
│   └── wisecow-deploy.timer              # 60s recurring timer
├── docs/
│   ├── architecture.md                   # Detailed architecture documentation
│   └── evidence/
│       ├── test-results.md               # Complete validation report & test matrix
│       ├── screenshots/README.md         # Browser screenshot availability note
│       └── terminal/                     # Timestamped command & log evidence (.txt)
├── Dockerfile                            # Non-root Debian slim container build
├── wisecow.sh                            # Wisecow HTTP server script
├── .dockerignore                         # Excludes .git, certs/, logs, local artifacts
├── .gitignore                            # Excludes private keys, certs/, logs, runtime FIFO
├── LICENSE                               # Apache License 2.0
└── README.md
```

---

## 5. Prerequisites

- Ubuntu Linux host (tested on Ubuntu 26.04.1 LTS)
- Docker Engine (`systemctl is-active docker` -> `active`)
- Minikube with Docker driver (`minikube start --driver=docker`)
- `minikube kubectl --` (or compatible `kubectl`)
- Git, OpenSSL, `curl`, `flock`, `python3`
- GitHub account with a Personal Access Token (PAT) having `read:packages` scope for local Minikube/Docker pulls from private GHCR

---

## 6. Docker Build and Execution

The `Dockerfile` uses `debian:bookworm-slim`, installs `bash`, `fortune-mod`, `fortunes-min`, `cowsay`, and `socat`, adds `/usr/games` to `PATH`, creates non-root user/group `wisecow` (`UID/GID 10001`), exposes `4499`, and runs `CMD ["./wisecow.sh"]`. `wisecow.sh` binds `socat` (`TCP-LISTEN:4499,reuseaddr,fork,backlog=64`) to spawn `./wisecow.sh --handle` per connection, HTML-escapes `&`, `<`, and `>`, and returns a single atomic HTTP/1.1 response. `.dockerignore` excludes `.git`, `certs/`, `*.log`, `.env*`, and `response`.

```bash
# Validate script syntax
bash -n wisecow.sh

# Build image
docker build -t wisecow:local .

# Run detached container on localhost:8080
docker run -d --name wisecow-local -p 127.0.0.1:8080:4499 wisecow:local

# Verify non-root execution and HTTP 200 response
docker exec wisecow-local id
curl -i http://127.0.0.1:8080/

# Clean up local test container/image
docker rm -f wisecow-local
docker rmi wisecow:local
```

---

## 7. Minikube & Kubernetes Deployment

### Start Minikube and Enable Ingress

```bash
minikube start --driver=docker
minikube status
```

Ensure Traefik Ingress Controller is installed and `traefik` is registered as the `IngressClass` in `kube-system`.

### Private GHCR Authentication Setup

Because `ghcr.io/akashranjan15/wisecow` is private, Kubernetes requires an `imagePullSecret` (`ghcr-secret`) in the `wisecow` namespace, and the host Docker daemon needs GHCR login so `scripts/deploy.sh` can run `docker manifest inspect`.

> **Never commit tokens or Secret manifests to Git.** Pass credentials via standard input or environment variables at creation time:

```bash
# Authenticate local Docker CLI to GHCR (for scripts/deploy.sh manifest checks)
echo "$GHCR_READ_TOKEN" | docker login ghcr.io -u "<GITHUB_USERNAME>" --password-stdin

# Create namespace first
minikube kubectl -- apply -f k8s/namespace.yaml

# Create Kubernetes imagePullSecret in the 'wisecow' namespace
minikube kubectl -- create secret docker-registry ghcr-secret \
  --namespace=wisecow \
  --docker-server=ghcr.io \
  --docker-username="<GITHUB_USERNAME>" \
  --docker-password="$GHCR_READ_TOKEN"
```

### Apply Base Kubernetes Manifests

> **Note on Bootstrap Image vs. Live Deployment:** `k8s/deployment.yaml` intentionally specifies a bootstrap image tag (`ghcr.io/akashranjan15/wisecow:3e130cee87006bec8b4213a381c8d1c3d0d92ad3`). After initial bootstrap, `scripts/deploy.sh` dynamically updates the live Deployment to the latest `main` commit SHA via `kubectl set image` without mutating `k8s/deployment.yaml` on every commit.

```bash
minikube kubectl -- apply -f k8s/namespace.yaml
minikube kubectl -- apply -f k8s/deployment.yaml
minikube kubectl -- apply -f k8s/service.yaml
minikube kubectl -- rollout status deployment/wisecow -n wisecow

# Test ClusterIP service locally
minikube kubectl -- port-forward -n wisecow svc/wisecow-service 8081:80
curl -i http://127.0.0.1:8081/
```

---

## 8. CI/CD Pipeline Architecture

### GitHub Actions CI (`.github/workflows/ci.yml`)

- **Triggers:** `push` to `main` and manual `workflow_dispatch`.
- **Permissions:** `contents: read`, `packages: write`.
- **Steps:**
  1. Checks out source (`actions/checkout@v6`) and verifies repository files.
  2. Validates `wisecow.sh` syntax (`bash -n wisecow.sh`).
  3. Builds `wisecow:ci` and starts a test container (`127.0.0.1:8080:4499`).
  4. Tests HTTP reliability via 5 sequential requests and 5 concurrent requests (`xargs -P 5`), verifying HTTP `200` and `<pre>` / `</pre>` / `^__^` Wisecow output, then removes `wisecow-ci-test`.
  5. Logs in to `ghcr.io` using `${{ secrets.GITHUB_TOKEN }}`, tags the image with `$GITHUB_SHA`, and pushes `ghcr.io/akashranjan15/wisecow:$GITHUB_SHA`.

> **Important Architectural Separation:** GitHub Actions **only** builds, tests, and publishes images to GHCR. It does **not** connect directly to the local Minikube cluster.

### Pull-Based Continuous Deployment (`scripts/deploy.sh`)

Local deployment is handled independently by `scripts/deploy.sh`:

1. Enforces strict mode (`set -euo pipefail`) and switches to the repository root (`cd "$(dirname "${BASH_SOURCE[0]}")/.."`).
2. Acquires an exclusive non-blocking file lock (`flock -n 9`) on `$HOME/.wisecow-deploy.lock` to prevent concurrent executions.
3. Fetches the latest remote commit SHA via `git ls-remote origin refs/heads/main`.
4. Compares `ghcr.io/akashranjan15/wisecow:$LATEST_SHA` against the live Deployment container image. If equal, verifies rollout status and exits `0` (no-op).
5. **Failed-Release Handling:** Checks `$HOME/.wisecow-failed-release`; if `$LATEST_SHA` previously failed rollout, skips redeployment to avoid crash loops.
6. Verifies image availability in GHCR via `docker manifest inspect`.
7. Verifies the current Deployment is healthy, updates the image with `minikube kubectl -- set image`, and waits up to `120s` for rollout completion.
8. **Rollback Behavior:** If `rollout status` fails, `deploy.sh` writes `$LATEST_SHA` to `$HOME/.wisecow-failed-release`, restores `$CURRENT_IMAGE` via `kubectl set image`, waits for rollback stabilization, and exits `1`. *(Implemented and verified by inspection; not force-triggered on the healthy cluster.)*

### Systemd Service & Timer Installation

On another Ubuntu machine, update the repository path inside `systemd/wisecow-deploy.service` (`ExecStart=/usr/bin/bash "/path/to/accuknox-devops-assessment/scripts/deploy.sh"`) to match your clone location:

```bash
mkdir -p ~/.config/systemd/user
cp systemd/wisecow-deploy.service systemd/wisecow-deploy.timer ~/.config/systemd/user/
systemctl --user daemon-reload

# Enable and start recurring 60-second CD polling
systemctl --user enable --now wisecow-deploy.timer

# Inspect status and logs
systemctl --user list-timers wisecow-deploy.timer
journalctl --user -u wisecow-deploy.service -f
```

---

## 9. TLS & Traefik HTTPS Configuration

External TLS traffic terminates at the Traefik Ingress Controller (`wisecow-ingress`), while internal Service-to-Pod traffic (`wisecow-service:80` -> Pod `:4499`) remains plain HTTP.

### Generate Self-Signed Certificate & Create TLS Secret

`certs/` and `*.key` are ignored by `.gitignore` and `.dockerignore`.

```bash
mkdir -p certs
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout certs/wisecow.key \
  -out certs/wisecow.crt \
  -subj "/CN=wisecow.test" \
  -addext "subjectAltName=DNS:wisecow.test"

chmod 600 certs/wisecow.key certs/wisecow.crt

minikube kubectl -- create secret tls wisecow-tls \
  --namespace=wisecow \
  --cert=certs/wisecow.crt \
  --key=certs/wisecow.key

minikube kubectl -- apply -f k8s/ingress.yaml
```

### Verify HTTPS Without Disabling Certificate Verification

```bash
# Terminal 1: Forward local port 8443 to Traefik HTTPS service port 443
minikube kubectl -- port-forward -n kube-system svc/traefik 8443:443

# Terminal 2: Certificate-verified HTTPS request with SNI/Host resolution
curl -v --cacert certs/wisecow.crt \
  --resolve wisecow.test:8443:127.0.0.1 \
  https://wisecow.test:8443

# Negative trust check (must reject untrusted self-signed cert with exit code 60)
curl --resolve wisecow.test:8443:127.0.0.1 https://wisecow.test:8443
```

---

## 10. Health Monitoring Scripts

### System Health Monitor (`scripts/system_health_monitor.py`)

Reads `/proc/stat`, `/proc/meminfo`, `shutil.disk_usage("/")`, and `/proc` PIDs every 10 seconds against default thresholds (`CPU > 80%`, `Memory > 80%`, `Disk > 80%`, `Processes > 500`), logging warnings/errors to `scripts/system_health.log`.

```bash
python3 scripts/system_health_monitor.py
# Press Ctrl+C for graceful shutdown
```

### Application Health Checker (`scripts/application_health_checker.py`)

Polls a target URL every 10 seconds (5-second timeout), classifies `2xx` responses as `UP` with response latency in milliseconds, treats non-`2xx`/timeouts/connection errors as `DOWN`, supports `--cacert` for custom CAs, and logs to `scripts/application_health.log`.

```bash
# Plain HTTP check (e.g. via Service port-forward)
python3 scripts/application_health_checker.py http://127.0.0.1:8081

# Certificate-verified HTTPS check (when wisecow.test resolves to Traefik/port-forward)
python3 scripts/application_health_checker.py https://wisecow.test:8443 --cacert certs/wisecow.crt
```

---

## 11. Validation Summary & Evidence

An independent end-to-end validation and reliability upgrade was executed on **2026-12-09** against final implementation commit & deployed image SHA `8426c62f6735dd7a26724e0a9e5d002cfc1e65b0` (following baseline validation on `44d15f1c08ed33e2459ace98999c174e0f198405`). Full test records are documented in [docs/evidence/test-results.md](docs/evidence/test-results.md).

### Key Observed Results

- **Docker Baseline (`DOC-01`, `DOC-02`):** Clean image build on `debian:bookworm-slim`, confirmed `uid=10001(wisecow)`, but baseline `nc -lN` + FIFO testing exposed empty/truncated responses (`Size: 0B` on Req 6; `curl (18)` on an earlier run).
- **Reliability Root Cause, Fix & Isolated Acceptance (`REL-01`, `REL-02`):**
  - *Root Cause:* Upstream `wisecow.sh` wrote HTTP responses across six `printf` calls to a named FIFO (causing mid-header/mid-body truncation in `9/100` rapid sequential checks) and used single-shot `nc -lN` + `sleep 0.01` (closing the listening socket per request and failing `13/20` concurrent requests with `curl (52)` / Traefik `502`).
  - *Fix:* Replaced `netcat-openbsd` with `socat` (`fork`, `reuseaddr`, `backlog=64`) in `Dockerfile` / `wisecow.sh`, eliminated the FIFO in favor of single-atomic `printf` stdout responses, added HTML escaping (`&`, `<`, `>`), added 5-second `read` timeouts for malformed/stalled clients, and added HTTP `readinessProbe`/`livenessProbe` to `k8s/deployment.yaml`.
  - *Isolated Container Acceptance Tests:* **30/30** sequential HTTP 200 (`0.079s`–`0.188s`), **20/20** concurrent HTTP 200 at concurrency `5` (`0.101s`–`0.159s`) with 100% `Content-Length` match and valid Wisecow HTML, resilient to 0-byte/malformed/partial disconnects, zero zombie processes, and clean `SIGTERM` stop in `2.832s` (`ExitCode=143`).
- **Final GitHub Actions CI & GHCR (`CI-01`, `CI-02`, `CI-03`):** Run [`48308677800`](https://github.com/Akashranjan15/accuknox-devops-assessment/actions/runs/48308677800) passed all 13 steps (including 5 sequential + 5 concurrent HTTP checks) and published `ghcr.io/akashranjan15/wisecow:8426c62f6735dd7a26724e0a9e5d002cfc1e65b0` (`sha256:e062b0ef...`), verified via `docker manifest inspect` and refreshed Chrome UI screenshots.
- **Automated CD & Live Probes (`CD-01`, `CD-02`, `CD-04`):** `flock` lock contention test blocked duplicate runs (`exit 1`); `wisecow-deploy.timer` automatically rolled the live Deployment forward to `:8426c62...` (`21.6s`) and was restored to `disabled`/`inactive`; `readinessProbe` and `livenessProbe` were patched onto the live Deployment (`wisecow-64b9db58fb-rn7rz`, `wisecow-64b9db58fb-rxlzw`, `1/1 Running`, `0` restarts); running `deploy.sh` from `/tmp` succeeded as a no-op.
- **Final Live Kubernetes & Traefik HTTPS Tests (`K8S-04`, `TLS-03`):**
  - *Live `wisecow-service` HTTP:* **30/30** sequential HTTP 200 (`0.088s`–`0.160s`) and **20/20** concurrent (`P=5`) HTTP 200 (`0.158s`–`0.260s`).
  - *Live Traefik Ingress HTTPS (`wisecow.test`):* `TLSv1.3` (`HTTP/2 200`) verified with `certs/wisecow.crt` (`SAN=DNS:wisecow.test`), untrusted cert rejected (`curl` exit `60`), **30/30** sequential HTTP 200 (`0.110s`–`0.176s`), and **20/20** concurrent (`P=5`) HTTP 200 (`0.173s`–`0.319s`) — up from `9/10` sequential and `2/5` concurrent on the pre-fix image, with `0` pod restarts.
- **Python Monitors (`MON-01`, `MON-02`):** Multi-sample system monitoring caught real host disk usage (`84.48% > 80%`) and isolated threshold alerts; application checker demonstrated live `UP -> DOWN -> UP` recovery, HTTPS `--cacert` verification, HTTP `503` warning, timeout handling, and clean `SIGINT` exit.

### Evidence Index

- Complete Test Matrix: [docs/evidence/test-results.md](docs/evidence/test-results.md)
- Architecture Reference: [docs/architecture.md](docs/architecture.md)
- Screenshots Overview: [docs/evidence/screenshots/README.md](docs/evidence/screenshots/README.md)
- **Browser Screenshots (Commit `8426c62`):**
  - GitHub Actions CI Success (`build-and-test`, 13/13 steps): [06-github-actions-success.png](docs/evidence/screenshots/06-github-actions-success.png)
  - Published GHCR Private Package (`8426c62f...`): [07-ghcr-published-image.png](docs/evidence/screenshots/07-ghcr-published-image.png)
  - Live Kubernetes Wisecow App (HTTP `port-forward` to `svc/wisecow-service`): [wisecow-k8s-http-browser.png](docs/evidence/screenshots/wisecow-k8s-http-browser.png)
- **Live Terminal Execution Screenshots ([docs/evidence/screenshots/terminal/README.md](docs/evidence/screenshots/terminal/README.md)):**
  - *Live Commands:* [01-environment-versions.png](docs/evidence/screenshots/terminal/01-environment-versions.png), [02-docker-build.png](docs/evidence/screenshots/terminal/02-docker-build.png), [03-docker-container-nonroot.png](docs/evidence/screenshots/terminal/03-docker-container-nonroot.png), [04-kubernetes-resources.png](docs/evidence/screenshots/terminal/04-kubernetes-resources.png), [05-kubernetes-probes.png](docs/evidence/screenshots/terminal/05-kubernetes-probes.png), [06-sequential-http.png](docs/evidence/screenshots/terminal/06-sequential-http.png), [07-concurrent-http.png](docs/evidence/screenshots/terminal/07-concurrent-http.png), [09-tls-https-verified.png](docs/evidence/screenshots/terminal/09-tls-https-verified.png), [10-tls-negative-untrusted.png](docs/evidence/screenshots/terminal/10-tls-negative-untrusted.png), [13-final-kubernetes-pods-sha.png](docs/evidence/screenshots/terminal/13-final-kubernetes-pods-sha.png)
  - *Live Status/Execution + Recorded/Appended Log Verification:* [08-systemd-cd-journal.png](docs/evidence/screenshots/terminal/08-systemd-cd-journal.png) (`systemctl status` + recorded `journalctl` rollout log), [11-system-health-monitor.png](docs/evidence/screenshots/terminal/11-system-health-monitor.png) (live monitor + `system_health.log` tail), [12-application-health-recovery.png](docs/evidence/screenshots/terminal/12-application-health-recovery.png) (live UP→DOWN→UP recovery + `application_health.log` tail)

#### Selected Visual Highlights

![GitHub Actions CI Success](docs/evidence/screenshots/06-github-actions-success.png)

![GHCR Published Image](docs/evidence/screenshots/07-ghcr-published-image.png)

![Wisecow Live Kubernetes Browser Output](docs/evidence/screenshots/wisecow-k8s-http-browser.png)

![Concurrent HTTP Test (20/20 Pass)](docs/evidence/screenshots/terminal/07-concurrent-http.png)

![TLSv1.3 Verified HTTPS Handshake](docs/evidence/screenshots/terminal/09-tls-https-verified.png)

![Final Kubernetes Pods and Deployed SHA](docs/evidence/screenshots/terminal/13-final-kubernetes-pods-sha.png)

- **Timestamped Terminal Text Logs:**
  - Environment & Cluster Baseline: [01-environment-versions.txt](docs/evidence/terminal/01-environment-versions.txt), [01-environment-services.txt](docs/evidence/terminal/01-environment-services.txt), [01-environment-k8s.txt](docs/evidence/terminal/01-environment-k8s.txt)
  - Docker Build & Runtime: [02-docker-validation.txt](docs/evidence/terminal/02-docker-validation.txt)
  - Kubernetes Manifests & Service: [03-kubernetes-validation.txt](docs/evidence/terminal/03-kubernetes-validation.txt)
  - GitHub Actions CI & GHCR: [04-github-actions-ci.txt](docs/evidence/terminal/04-github-actions-ci.txt), [04-ghcr-and-ci-logs.txt](docs/evidence/terminal/04-ghcr-and-ci-logs.txt)
  - Automated CD & Systemd: [05-cd-prechecks.txt](docs/evidence/terminal/05-cd-prechecks.txt), [05-cd-timer-start.txt](docs/evidence/terminal/05-cd-timer-start.txt), [05-cd-execution.txt](docs/evidence/terminal/05-cd-execution.txt)
  - TLS & HTTPS Validation: [06-tls-https-validation.txt](docs/evidence/terminal/06-tls-https-validation.txt)
  - System Health Monitor: [07-system-health-monitor.txt](docs/evidence/terminal/07-system-health-monitor.txt)
  - Application Health Checker: [08-application-health-checker.txt](docs/evidence/terminal/08-application-health-checker.txt)
  - Reliability Baseline vs. Acceptance Tests: [09-reliability-baseline-repro.txt](docs/evidence/terminal/09-reliability-baseline-repro.txt), [10-reliability-acceptance-tests.txt](docs/evidence/terminal/10-reliability-acceptance-tests.txt)
  - Final Release (`8426c62`) CI, CD, Probes & Live HTTP/HTTPS Tests: [11-final-ci-and-ghcr.txt](docs/evidence/terminal/11-final-ci-and-ghcr.txt), [12-final-cd-and-probes-deploy.txt](docs/evidence/terminal/12-final-cd-and-probes-deploy.txt), [13-final-live-http-https-tests.txt](docs/evidence/terminal/13-final-live-http-https-tests.txt)

---

## 12. Known Limitations

1. **Fork-Per-Connection Model (`socat` + Bash):** While `socat` resolves the listening gap, FIFO race, and bounded concurrency failures, each HTTP request still forks a Bash subshell running `fortune | cowsay` (`~90–160ms` latency) with `Connection: close`. It is designed for moderate assessment/demo traffic rather than high-throughput production workloads.
2. **Self-Signed Certificate:** `wisecow.crt` is self-signed for `wisecow.test` and requires explicit `--cacert certs/wisecow.crt` (or local trust installation) and local hostname resolution (`--resolve` or `/etc/hosts`).
3. **Rollback Path Untested at Runtime:** Automated rollback and `~/.wisecow-failed-release` skipping in `scripts/deploy.sh` were verified by code review rather than intentionally breaking the running Deployment.
4. **Hardcoded User Path in `systemd/wisecow-deploy.service`:** The service unit uses `%h/Akash Project/accuknox-devops-assessment/scripts/deploy.sh` and must be adjusted if cloned elsewhere.

---

## 13. Troubleshooting

- **`ImagePullBackOff` in Minikube:** Verify `ghcr-secret` exists in namespace `wisecow` with a valid `read:packages` token (`minikube kubectl -- get secret ghcr-secret -n wisecow`).
- **`docker manifest inspect` fails in `deploy.sh`:** Re-authenticate local Docker (`docker login ghcr.io`) using a token with `read:packages`.
- **Skipped release in `deploy.sh`:** Check if `~/.wisecow-failed-release` contains the target SHA; once the root cause is fixed, remove `~/.wisecow-failed-release` to retry.
- **HTTPS `curl (60)` error:** Pass `--cacert certs/wisecow.crt` and `--resolve wisecow.test:8443:127.0.0.1` matching the Traefik `port-forward` port.
- **Stale `response` FIFO locally:** If running `./wisecow.sh` directly on the host leaves a `response` named pipe, it is ignored by `.gitignore` and `.dockerignore`.

---

## 14. Security Considerations

- Containers run as non-root `wisecow` (`UID/GID 10001`).
- Private keys (`certs/wisecow.key`) have `0600` permissions and are excluded from Git (`.gitignore`) and Docker builds (`.dockerignore`).
- Repository visibility remains **Private** (`isPrivate: true`).
- GitHub Actions uses short-lived `${{ secrets.GITHUB_TOKEN }}` scoped strictly to `contents: read` and `packages: write`.
- TLS certificate verification is enforced in both `curl` checks and `application_health_checker.py` (`ssl.create_default_context`).

---

## 15. Attribution & License

- **Original Application:** Forked/adapted from [`nyrahul/wisecow`](https://github.com/nyrahul/wisecow).
- **License:** Licensed under the [Apache License 2.0](LICENSE).
