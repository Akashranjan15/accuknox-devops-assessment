# Browser Screenshots & Visual Evidence

Genuine screenshots captured from the live environment on 2026-12-09:

- [`06-github-actions-success.png`](06-github-actions-success.png) — GitHub Actions `Wisecow CI Pipeline` run `#7` (`48299239461`) showing all 13 `build-and-test` steps passing on commit `44d15f1`.
- [`07-ghcr-published-image.png`](07-ghcr-published-image.png) — Private GHCR `wisecow` package showing tagged SHA image `44d15f1c08ed33e2459ace98999c174e0f198405` marked `Latest` and prior SHA tags.
- [`wisecow-k8s-http-browser.png`](wisecow-k8s-http-browser.png) — Live Wisecow application rendered in Google Chrome via temporary `kubectl port-forward` to `svc/wisecow-service`.

*(CLI/terminal validations—Docker, Kubernetes, systemd/journalctl, OpenSSL/Traefik TLSv1.3 HTTPS checks, and Python monitoring runs—are stored as genuine timestamped terminal logs in [`../terminal/`](../terminal/) rather than fabricated terminal images.)*
