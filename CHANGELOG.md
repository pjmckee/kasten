# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---
## [9.0.10-bb.0] (2026-11-06)
### Added
- Initial Big Bang package for Veeam Kasten, wrapping the upstream `kasten/k10` 9.0.10 chart as `upstream`
- Iron Bank images from `registry1.dso.mil/ironbank/veeam/kasten` plus Iron Bank Prometheus, config reloader, and Dex
- `bb-common` 1.6.1 for NetworkPolicies, Istio (sidecar and ambient), AuthorizationPolicies, and the dashboard route
- PeerAuthentication that lets the Kubernetes API server reach the Kasten aggregated API server under Istio
- ServiceMonitor, PrometheusRule, and the upstream Grafana dashboards for Big Bang monitoring
- Gluon script test that backs up, deletes, and restores a test namespace (optionally exporting to S3)
