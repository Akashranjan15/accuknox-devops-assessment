# Live Terminal Execution Screenshots

All 13 screenshots below were captured manually using Ubuntu Print Screen on GNOME Wayland from a visible GNOME Terminal (`Akash@Aravinth-Ubuntu:~/Akash Project/accuknox-devops-assessment$`) during live execution of each validation task on 2026-12-09.

## Live Executed Commands

| # | Screenshot | Validation Task | Notes |
| :-: | :--- | :--- | :--- |
| 1 | [`01-environment-versions.png`](01-environment-versions.png) | Environment & tool versions (`docker`, `minikube`, `kubectl`, `python3`, `openssl`, `minikube status`) | Live command |
| 2 | [`02-docker-build.png`](02-docker-build.png) | Docker image build (`docker build -t wisecow:validation-shot .`) | Live command |
| 3 | [`03-docker-container-nonroot.png`](03-docker-container-nonroot.png) | Container run, `docker ps`, `id` (`uid=10001(wisecow)`), `docker top`, `docker logs`, `curl -i` | Live command |
| 4 | [`04-kubernetes-resources.png`](04-kubernetes-resources.png) | Deployment, Pods, Service, EndpointSlices, Ingress, and IngressClass | Live command |
| 5 | [`05-kubernetes-probes.png`](05-kubernetes-probes.png) | Kubernetes `readinessProbe` & `livenessProbe` config + Pod readiness | Live command |
| 6 | [`06-sequential-http.png`](06-sequential-http.png) | 30 sequential HTTP requests against live `svc/wisecow-service` (`30/30` HTTP 200) | Live command |
| 7 | [`07-concurrent-http.png`](07-concurrent-http.png) | 20 concurrent HTTP requests (`P=5`) against live `svc/wisecow-service` (`20/20` PASS) | Live command |
| 8 | [`08-systemd-cd-journal.png`](08-systemd-cd-journal.png) | Live `systemctl --user status` + recorded `journalctl` log of `8426c62` automated CD rollout | Live status + recorded `journalctl` rollout log |
| 9 | [`09-tls-https-verified.png`](09-tls-https-verified.png) | TLSv1.3 handshake, OpenSSL cert/SAN verification, and HTTP/2 `200` via Traefik Ingress | Live command |
| 10 | [`10-tls-negative-untrusted.png`](10-tls-negative-untrusted.png) | Negative untrusted cert test without `--cacert` (`curl` exit `60`) | Live command |
| 11 | [`11-system-health-monitor.png`](11-system-health-monitor.png) | Live `system_health_monitor.py` execution (2 samples, Disk & Process alerts, SIGINT stop) + `system_health.log` tail | Live execution + new log tail |
| 12 | [`12-application-health-recovery.png`](12-application-health-recovery.png) | Live `application_health_checker.py` UP → DOWN → UP recovery + `application_health.log` tail | Live execution + new log tail |
| 13 | [`13-final-kubernetes-pods-sha.png`](13-final-kubernetes-pods-sha.png) | Final `git rev-parse HEAD`, rollout status, and both Pods running `:8426c62...` (`0` restarts) | Live command |

*(Full timestamped CLI outputs from earlier baseline, reliability reproduction, acceptance tests, and live Traefik HTTPS load tests are preserved in [`../../terminal/`](../../terminal/).)*
