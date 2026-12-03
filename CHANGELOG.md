# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---
## [9.0.10-bb.0] (2026-11-06)
### Added
- Initial Big Bang package for Veeam Kasten, wrapping the upstream `kasten/k10` 9.0.10 chart as `upstream`
- Iron Bank images from `registry1.dso.mil/ironbank/veeam/kasten` plus Iron Bank Prometheus, config reloader, and Dex
- `bb-common` 1.6.1 for NetworkPolicies, Istio (sidecar and ambient), AuthorizationPolicies, and the dashboard route
- Istio support for the Kasten aggregated API server: port 10250 skips the sidecar in sidecar mode and is PERMISSIVE in ambient mode, so the Kubernetes API server can reach it
- ServiceMonitor (selected by release, since the upstream alias sets app.kubernetes.io/name=upstream), PrometheusRule, and the upstream Grafana dashboards for Big Bang monitoring
- ServiceMonitor scrapes over HTTP/1.1 (`enableHttp2: false`) so Istio sidecars can proxy the non-HTTP-named ports 8001-8003
- PrometheusRule alerts for missing metrics, down services, pods that are not ready (completed pods are not counted), and failed Kasten actions
- Istio CNI NetworkAttachmentDefinition for OpenShift
- Gluon script test that backs up, deletes, and restores a test namespace (optionally exporting to S3), with test-only RBAC that is removed when the test succeeds
