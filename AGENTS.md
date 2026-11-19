# AGENTS.md

<!-- big-bang-agents-standard: 1 -->

## Repository Purpose

This repository owns Big Bang's Veeam Kasten package. It wraps the upstream
`kasten/k10` chart and adds Iron Bank images, hardened defaults, `bb-common`
network, Istio, and route integration, a PeerAuthentication for the aggregated
API server, monitoring (ServiceMonitor, PrometheusRule, dashboards), and a
deployed backup/restore test.

Make wrapper defaults, Big Bang resources, and test changes here. Make source
pins, global policy, Kyverno exceptions, SSO wiring, and global-to-package value
mapping in the Big Bang umbrella. Kasten services, CRDs, APIs, and backup
semantics remain upstream-owned.

## Sources of Truth

- `chart/Chart.yaml`, `chart/Chart.lock`, and `chart/charts/` define the wrapper,
  upstream `k10` alias, libraries, images, and versions.
- `chart/values.yaml` defines Big Bang values and the `upstream` passthrough
  entry point for the complete upstream chart surface.
- `chart/templates/bigbang/` defines the ServiceMonitor, PrometheusRule,
  aggregated API PeerAuthentication, and the OpenShift Istio CNI
  NetworkAttachmentDefinition.
- `chart/templates/tests/`, `chart/tests/scripts/`, and `tests/*.yaml` define the
  live backup/restore test and umbrella package-CI selection; object storage is
  the external Garage provided by Big Bang CI.
- [`docs/BBCHANGES.md`](docs/BBCHANGES.md) and
  [`docs/DEVELOPMENT_MAINTENANCE.md`](docs/DEVELOPMENT_MAINTENANCE.md) define
  Big Bang modifications, upgrades, and integration testing.
- Upstream authorities are the [Kasten documentation](https://docs.kasten.io/latest/),
  [release notes](https://docs.kasten.io/latest/releasenotes), and the
  [Iron Bank install guide](https://docs.kasten.io/latest/install/ironbank).

## Working Rules

- Keep general upstream configuration under `upstream`; keep only Big Bang-owned
  integration values at the top level.
- Set an `upstream` value in `chart/values.yaml` only when Big Bang must differ
  from the upstream default, and record it in `docs/BBCHANGES.md`.
- Keep the upstream chart version, wrapper suffix, `appVersion`,
  `upstream.global.image.tag`, and the `helm.sh/images` list aligned. Every image
  must exist in Iron Bank at that tag.
- `global.ironbank.enabled` makes the upstream render fail if unsupported
  subcharts (Grafana sidecars, Prometheus alertmanager, kube-state-metrics,
  node-exporter, pushgateway) are enabled. Do not enable them.
- The aggregated API server is called by the Kubernetes API server from outside
  the mesh. Keep the PeerAuthentication and the `kubeAPI` ingress rule for port
  10250 together.
- The upstream Grafana dashboards select `namespace="kasten-io"` and
  `service="<name>"` without the `-svc` suffix. Keep the ServiceMonitor relabeling
  and the `kasten-io` namespace aligned with them.
- Treat backup success as incomplete until a restore proves resources and data
  are usable.

## Commands

Run read-only checks from the repository root:

```sh
helm dependency list chart
helm lint chart
helm template k10 chart -n kasten-io --kube-version 1.35.0
```

`helm dependency update ./chart` is networked, needs a registry1 login, and
rewrites `Chart.lock` and `chart/charts/`. The Gluon test creates and deletes a
namespace, Kasten policies, actions, and restore points.

## Safety and Credentials

Kasten has cluster-admin access and handles cloud credentials, encryption keys,
and backup data. Use disposable clusters and isolated buckets for testing, never
commit location profile credentials or license keys, and never run the test
against production namespaces.
