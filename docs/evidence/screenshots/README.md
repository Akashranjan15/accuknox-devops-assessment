# Browser & Terminal Screenshots Index

## 1. Browser Screenshots (Commit `8426c62f6735dd7a26724e0a9e5d002cfc1e65b0`)

- [`06-github-actions-success.png`](06-github-actions-success.png) — GitHub Actions `Wisecow CI Pipeline` run `#8` (`48308677800`) showing all 13 `build-and-test` steps passing on commit `8426c62`.
- [`07-ghcr-published-image.png`](07-ghcr-published-image.png) — Private GHCR `wisecow` package showing tagged SHA image `8426c62f6735dd7a26724e0a9e5d002cfc1e65b0` marked `Latest`.
- [`wisecow-k8s-http-browser.png`](wisecow-k8s-http-browser.png) — Live Wisecow application served by the `8426c62` Kubernetes pods in Google Chrome via temporary `kubectl port-forward` to `svc/wisecow-service`.

## 2. Live Terminal Execution Screenshots (`terminal/`)

All 13 manually captured GNOME Terminal screenshots (real user/host prompt, live executed commands, plus `journalctl`/monitor log tails where noted) are indexed in [`terminal/README.md`](terminal/README.md).

## 3. Timestamped Text Evidence (`../terminal/`)

Raw timestamped terminal transcripts (baseline reproduction, isolated acceptance tests, and live load checks) are stored in [`../terminal/`](../terminal/).
