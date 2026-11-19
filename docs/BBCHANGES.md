# Big Bang Changes to the Kasten Chart

This package wraps the upstream [`kasten/k10`](https://artifacthub.io/packages/helm/kasten/k10) chart without modifying it.
The upstream chart is a dependency aliased as `upstream`, so every upstream value is set under `upstream:`.
Everything Big Bang adds lives in `chart/templates/bigbang/`, `chart/templates/tests/`, and the top-level keys of `chart/values.yaml`.

## Dependencies

| Dependency | Alias | Purpose |
| --- | --- | --- |
| `k10` (https://charts.kasten.io) | `upstream` | The Kasten application chart |
| `bb-common` | `bb-common` | NetworkPolicies, Istio PeerAuthentication, Sidecar, AuthorizationPolicies, ServiceEntries, and the dashboard VirtualService |
| `gluon` | `gluon` | The Helm test (script runner) |

## Default value changes under `upstream`

`chart/values.yaml` sets only the `upstream` values that differ from the upstream chart's defaults:

| Value | Upstream default | Big Bang default | Why |
| --- | --- | --- | --- |
| `global.image.registry` | `gcr.io/kasten-images` | `registry1.dso.mil/ironbank/veeam/kasten` | Iron Bank images |
| `global.image.tag` | chart version | `9.0.10` | Pinned so Renovate can track it |
| `global.images.prometheus` | Kasten image | Iron Bank `opensource/prometheus/prometheus` | No Veeam-built Prometheus in Iron Bank |
| `global.images.configmap-reload` | Kasten image | Iron Bank `opensource/prometheus-operator/prometheus-config-reloader` | Same |
| `global.images.dex` | `ghcr.io/dexidp/dex` | Iron Bank `opensource/dexidp/dex` | Used only with LDAP or OpenShift auth |
| `global.ironbank.enabled` | unset | `true` | Kasten's documented Iron Bank mode; fails the render if unsupported subcharts are enabled |
| `global.imagePullSecret` | `""` | `private-registry` | The pull secret Big Bang creates in every package namespace. The umbrella sets it back to `""` when no registry credentials are configured |
| `global.copyImagePullSecretsToAppNamespaces` | `false` | `true` | On Kubernetes 1.35+, worker pods that Kasten starts in application namespaces need the pull secret there |
| `global.podAnnotations."traffic.sidecar.istio.io/excludeInboundPorts"` | unset | `"10250"` | The aggregated API Service names its TLS port `http`, so an Istio sidecar parses the Kubernetes API server's TLS as plaintext HTTP and closes the connection (`FailedDiscoveryCheck ... EOF`). Only `aggregatedapis-svc` listens on 10250 |
| `services.securityContext.runAsGroup` | unset | `1000` | `require-non-root-group` Kyverno policy |
| `prometheus.server.containerSecurityContext` / `prometheus.configmapReload.prometheus.containerSecurityContext` | seccomp only | adds `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, drop `ALL` | `disallow-privilege-escalation` and `require-drop-all-capabilities` |
| `auth.tokenAuth.enabled` | `false` | `true` | The dashboard is published on the Istio gateway, so it must not be open. The umbrella switches to OIDC when SSO is enabled |
| `metering.mode` | `""` | `airgap` | Stops Kasten's license and usage reporting to Veeam, so an install never depends on, or sends data to, an outside service. NetworkPolicies alone do not block it, because object storage egress allows HTTPS |

The Big Bang umbrella sets these upstream values from its own configuration. The package leaves them at the upstream default:

| Value | Upstream default | Set by the umbrella | Why |
| --- | --- | --- | --- |
| `networkPolicy.create` | `true` | `false` when bb-common NetworkPolicies are enabled | Upstream policies allow the gateway and aggregated API from every namespace |
| `prometheus.networkPolicy.enabled` | `true` | `false` when bb-common NetworkPolicies are enabled | Upstream policy allows Kasten Prometheus (9090) from every namespace |
| `grafana.dashboards.enabled` | `false` | `true` when Grafana and metrics scraping are enabled | Installs the upstream Kasten dashboards for the Grafana sidecar |
| `grafana.link` | `""` | `https://grafana.<domain>` when Grafana is enabled | Links the Kasten dashboard to Big Bang Grafana |
| `global.image.pullPolicy` | `Always` | the global `imagePullPolicy` | Same pull policy as every other package |
| `auth.oidcAuth.*` and `auth.tokenAuth.enabled` | token auth | OIDC with the global `sso` settings when `packages.kasten.sso.enabled` is true | Single sign-on |
| `cacertconfigmap.name` | `""` | the SSO certificate authority ConfigMap, when SSO is on and `sso.certificateAuthority.cert` is set | Trust an identity provider with a private certificate authority |
| `scc.create` | `false` | `true` when `openshift` is true | Kasten's SecurityContextConstraints |
| `prometheus.server.baseURL` / `prefixURL` | `/k10/prometheus/` | `/<release name>/prometheus/` when the release is not named `k10` | Kasten's own Prometheus must be served under the release path |

## Big Bang templates

| Template | Renders when | What it does |
| --- | --- | --- |
| `bigbang/servicemonitor.yaml` | `monitoring.enabled` | Scrapes `/metrics` on every Kasten service port (8000-8003), selected by release because the upstream alias makes `app.kubernetes.io/name` equal `upstream`. Relabels `service` to match Kasten's own Prometheus so the upstream dashboards work, and scrapes over HTTP/1.1 because Istio sidecars proxy the non-HTTP-named ports 8001-8003 as TCP |
| `bigbang/prometheusrule.yaml` | `monitoring.enabled` and `monitoring.prometheusRule.enabled` | Alerts for missing metrics, down services, pods that are not ready, and failed actions (`action_ended_total{state="failed"}`, the counter the upstream dashboards use) |
| `bigbang/peerauthentication-aggregatedapis.yaml` | `bb-common.istio.enabled` and `aggregatedApis.permissiveMtls` | Sets port 10250 on `aggregatedapis-svc` to PERMISSIVE so the Kubernetes API server, which is outside the mesh, can call the `*.kio.kasten.io` APIServices in ambient mode (in sidecar mode the port bypasses the sidecar entirely; see `excludeInboundPorts` above) |
| `bigbang/network-attachment-definition.yaml` | `bb-common.istio.enabled` and `openshift` | The `istio-cni` NetworkAttachmentDefinition that OpenShift needs in the namespace for Istio sidecar injection |
| `tests/backup-restore.yaml` | `bbtests.enabled` | Gluon script test, a test-only ClusterRole for creating the test namespace and Kasten actions, and a Role for the location profile Secret in the release namespace. Helm removes the RBAC when the test succeeds |

## bb-common NetworkPolicies

When `bb-common.networkPolicies.enabled` is true the namespace is default-deny for ingress and egress, with these additions:

- Ingress from the Kubernetes API to `aggregatedapis-svc:10250`.
- Ingress to the Kasten services on 8000-8003 from Prometheus and Alloy metrics (toggled by the umbrella).
- Ingress from the Istio ingress gateway to the Kasten gateway on 8000 (generated by the `kasten` inbound route).
- Egress from every pod in the namespace to the Kubernetes API and to the `storage-subnets` definition (object storage for location profiles).
  The rule covers every pod because the Kasten services and the short-lived worker pods they start all read and write backup data.
- Egress to Tempo on 9411 for Istio sidecar traces (toggled by the umbrella).

## Dashboard route

The `kasten` inbound route publishes `kasten.<domain>`, redirects `/` to `/<release name>/`, and sends everything else to the `gateway` service on port 80.
Kasten serves the dashboard under `/<release name>/`, so the umbrella installs the release as `k10`.
