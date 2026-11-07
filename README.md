<!-- Warning: Do not manually edit this file. See notes on gluon + helm-docs at the end of this file for more information. -->
# kasten

![Version: 9.0.10-bb.0](https://img.shields.io/badge/Version-9.0.10--bb.0-informational?style=flat-square)  ![AppVersion: 9.0.10](https://img.shields.io/badge/AppVersion-9.0.10-informational?style=flat-square)  ![Maintenance Track: bb_integrated](https://img.shields.io/badge/Maintenance_Track-bb_integrated-green?style=flat-square)

Big Bang package for Veeam Kasten, a Kubernetes backup, restore, disaster recovery, and application mobility platform

## Upstream References

- <https://www.veeam.com/products/cloud/kubernetes-data-protection.html>
- <https://docs.kasten.io/latest/>

## Upstream Release Notes

- [Find our upstream application release notes here](https://docs.kasten.io/latest/releasenotes)
- [and the upstream chart values here](https://artifacthub.io/packages/helm/kasten/k10?modal=values)

## Learn More

- [Application Overview](docs/overview.md)
- [Other Documentation](docs/)

## Pre-Requisites

- Kubernetes Cluster deployed
- Kubernetes config installed in `~/.kube/config`
- Helm installed

Kubernetes: `>=1.33.0-0`

Install Helm

https://helm.sh/docs/intro/install/

## Deployment

- Clone down the repository
- cd into directory

```bash
helm install k10 chart/ --namespace kasten-io --create-namespace
```

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.domain | string | `"dev.bigbang.mil"` | Domain used to build the Kasten dashboard host name (`kasten.<domain>`). |
| openshift | bool | `false` | Set to true when deploying on OpenShift. Passed through from the Big Bang umbrella. |
| monitoring.enabled | bool | `false` | Toggle Big Bang monitoring integration: ServiceMonitor, PrometheusRule, and Kasten Grafana dashboards. The Big Bang umbrella sets this when Prometheus or Alloy metrics scraping is enabled. |
| monitoring.serviceMonitor.additionalLabels | object | `{}` | Additional labels for the Kasten ServiceMonitor. |
| monitoring.serviceMonitor.interval | string | `"30s"` | Scrape interval for Kasten service metrics. |
| monitoring.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout for Kasten service metrics. |
| monitoring.serviceMonitor.scheme | string | `"http"` | Scrape scheme. The Big Bang umbrella sets `https` when Istio sidecar mTLS is in use. |
| monitoring.serviceMonitor.tlsConfig | object | `{}` | TLS configuration for the ServiceMonitor endpoints. The Big Bang umbrella sets the Istio sidecar certificates when needed. |
| monitoring.serviceMonitor.enableHttp2 | bool | `false` | Scrape over HTTP/2. Keep false: with Istio sidecars, ports 8001-8003 are proxied as TCP and the Kasten services speak HTTP/1.1. |
| monitoring.prometheusRule.enabled | bool | `true` | Create a PrometheusRule with Kasten availability and action-failure alerts. |
| monitoring.prometheusRule.additionalLabels | object | `{}` | Additional labels for the PrometheusRule. |
| aggregatedApis.permissiveMtls | bool | `true` | When Istio is enabled, set port 10250 on the Kasten aggregated API server to PERMISSIVE mTLS. The Kubernetes API server is outside the mesh and cannot present a mesh certificate, so the `*.kio.kasten.io` APIServices are unavailable without this. |
| bb-common.istio.enabled | bool | `false` |  |
| bb-common.istio.sidecar.enabled | bool | `false` |  |
| bb-common.istio.sidecar.outboundTrafficPolicyMode | string | `"REGISTRY_ONLY"` |  |
| bb-common.istio.serviceEntries.custom | list | `[]` |  |
| bb-common.istio.authorizationPolicies.enabled | bool | `false` |  |
| bb-common.istio.authorizationPolicies.custom | list | `[]` |  |
| bb-common.istio.mtls.mode | string | `"STRICT"` |  |
| bb-common.networkPolicies.enabled | bool | `false` |  |
| bb-common.networkPolicies.ingress.definitions.kubeAPI.from[0].ipBlock.cidr | string | `"192.168.0.0/16"` |  |
| bb-common.networkPolicies.ingress.definitions.kubeAPI.from[1].ipBlock.cidr | string | `"172.16.0.0/12"` |  |
| bb-common.networkPolicies.ingress.definitions.kubeAPI.from[2].ipBlock.cidr | string | `"10.0.0.0/8"` |  |
| bb-common.networkPolicies.ingress.to.aggregatedapis:10250.podSelector.matchLabels.run | string | `"aggregatedapis-svc"` |  |
| bb-common.networkPolicies.ingress.to.aggregatedapis:10250.from.definition.kubeAPI | bool | `true` |  |
| bb-common.networkPolicies.ingress.to.kasten:[8000,8001,8002,8003].podSelector.matchLabels."app.kubernetes.io/name" | string | `"upstream"` |  |
| bb-common.networkPolicies.ingress.to.kasten:[8000,8001,8002,8003].from.k8s.monitoring-monitoring-kube-prometheus@monitoring/prometheus | bool | `false` |  |
| bb-common.networkPolicies.ingress.to.kasten:[8000,8001,8002,8003].from.k8s.alloy-alloy-metrics@alloy/alloy-metrics | bool | `false` |  |
| bb-common.networkPolicies.egress.definitions.storage-subnets.to[0].ipBlock.cidr | string | `"0.0.0.0/0"` |  |
| bb-common.networkPolicies.egress.definitions.storage-subnets.ports[0].port | int | `443` |  |
| bb-common.networkPolicies.egress.definitions.storage-subnets.ports[0].protocol | string | `"TCP"` |  |
| bb-common.networkPolicies.egress.from.*.to.k8s.tempo/tempo:9411 | bool | `false` |  |
| bb-common.networkPolicies.egress.from.*.to.definition.kubeAPI | bool | `true` |  |
| bb-common.networkPolicies.egress.from.*.to.definition.storage-subnets | bool | `false` |  |
| bb-common.routes.inbound.kasten.enabled | bool | `false` |  |
| bb-common.routes.inbound.kasten.gateways[0] | string | `"istio-gateway/public-ingressgateway"` |  |
| bb-common.routes.inbound.kasten.hosts[0] | string | `"kasten.{{ .Values.global.domain }}"` |  |
| bb-common.routes.inbound.kasten.service | string | `"gateway"` |  |
| bb-common.routes.inbound.kasten.port | int | `80` |  |
| bb-common.routes.inbound.kasten.containerPort | int | `8000` |  |
| bb-common.routes.inbound.kasten.selector.service | string | `"gateway"` |  |
| bb-common.routes.inbound.kasten.http[0].match[0].uri.exact | string | `"/"` |  |
| bb-common.routes.inbound.kasten.http[0].redirect.uri | string | `"/k10/"` |  |
| bb-common.routes.inbound.kasten.http[1].route[0].destination.host | string | `"gateway"` |  |
| bb-common.routes.inbound.kasten.http[1].route[0].destination.port.number | int | `80` |  |
| upstream.networkPolicy | object | `{"create":true}` | Kasten creates its own NetworkPolicies. Big Bang disables them when bb-common NetworkPolicies are enabled because the upstream policies allow ingress to the gateway and aggregated API from any namespace. |
| upstream.auth.tokenAuth.enabled | bool | `true` | Big Bang default: require a Kubernetes service account token to sign in to the dashboard. The Big Bang umbrella switches to OIDC when `packages.kasten.sso.enabled` is true. |
| upstream.eula.accept | bool | `false` | Accept the Kasten EULA at install time. When true, `upstream.eula.company` and `upstream.eula.email` are required. When false, the EULA is accepted in the dashboard on first login. |
| upstream.metering.mode | string | `"airgap"` | `airgap` stops Kasten from reporting license and usage data to Veeam over the internet. Big Bang defaults to airgap because NetworkPolicies block internet egress by default. |
| upstream.global.podAnnotations."traffic.sidecar.istio.io/excludeInboundPorts" | string | `"10250"` |  |
| upstream.global.image.registry | string | `"registry1.dso.mil/ironbank/veeam/kasten"` |  |
| upstream.global.image.tag | string | `"9.0.10"` |  |
| upstream.global.image.pullPolicy | string | `"Always"` |  |
| upstream.global.images.prometheus | string | `"registry1.dso.mil/ironbank/opensource/prometheus/prometheus:v3.16.0"` |  |
| upstream.global.images.configmap-reload | string | `"registry1.dso.mil/ironbank/opensource/prometheus-operator/prometheus-config-reloader:v0.94.2"` |  |
| upstream.global.images.dex | string | `"registry1.dso.mil/ironbank/opensource/dexidp/dex:v2.46.1"` |  |
| upstream.global.ironbank.enabled | bool | `true` |  |
| upstream.global.imagePullSecret | string | `"private-registry"` |  |
| upstream.global.copyImagePullSecretsToAppNamespaces | bool | `true` |  |
| upstream.services.securityContext.runAsGroup | int | `1000` |  |
| upstream.prometheus.configmapReload.prometheus.containerSecurityContext.allowPrivilegeEscalation | bool | `false` |  |
| upstream.prometheus.configmapReload.prometheus.containerSecurityContext.readOnlyRootFilesystem | bool | `true` |  |
| upstream.prometheus.configmapReload.prometheus.containerSecurityContext.capabilities.drop[0] | string | `"ALL"` |  |
| upstream.prometheus.server.containerSecurityContext.allowPrivilegeEscalation | bool | `false` |  |
| upstream.prometheus.server.containerSecurityContext.readOnlyRootFilesystem | bool | `true` |  |
| upstream.prometheus.server.containerSecurityContext.capabilities.drop[0] | string | `"ALL"` |  |
| upstream.grafana.dashboards.enabled | bool | `false` | Install the Kasten Grafana dashboards as ConfigMaps. The Big Bang umbrella enables this with Grafana. |
| bbtests.enabled | bool | `false` |  |
| bbtests.scripts.image | string | `"registry1.dso.mil/ironbank/big-bang/devops-tester:1.4"` |  |
| bbtests.scripts.envs.TEST_NAMESPACE | string | `"kasten-bbtest"` |  |
| bbtests.scripts.envs.TEST_IMAGE | string | `"registry1.dso.mil/ironbank/big-bang/base:2.1.0"` |  |
| bbtests.scripts.envs.DASHBOARD_PATH | string | `"{{ .Release.Name }}"` |  |
| bbtests.scripts.envs.S3_ENDPOINT | string | `""` |  |
| bbtests.scripts.envs.S3_BUCKET | string | `"kasten"` |  |
| bbtests.scripts.envs.S3_REGION | string | `"us-east-1"` |  |
| bbtests.scripts.envs.S3_SKIP_SSL_VERIFY | string | `"true"` |  |
| bbtests.scripts.secretEnvs[0].name | string | `"KASTEN_NAMESPACE"` |  |
| bbtests.scripts.secretEnvs[0].valueFrom.fieldRef.fieldPath | string | `"metadata.namespace"` |  |

## Contributing

Please see the [contributing guide](./CONTRIBUTING.md) if you are interested in contributing.

---

_This file is programatically generated using `helm-docs` and some BigBang-specific templates. The `gluon` repository has [instructions for regenerating package READMEs](https://repo1.dso.mil/big-bang/product/packages/gluon/-/blob/master/docs/bb-package-readme.md)._
