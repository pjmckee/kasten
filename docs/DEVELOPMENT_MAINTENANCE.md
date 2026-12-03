# Kasten Development and Maintenance Guide

## How to upgrade the Kasten package chart

1. Start from the Renovate branch, or create a branch from `main`.
2. Read the upstream [release notes](https://docs.kasten.io/latest/releasenotes) for every version between the current and target versions.
   Look for removed or renamed values, new images, new Services or ports, and Kubernetes version support changes.
3. Update `chart/Chart.yaml`:
   - `dependencies[name=k10].version` and `appVersion` to the new Kasten version.
   - `version` to `<new version>-bb.0`.
   - Every `helm.sh/images` entry under `registry1.dso.mil/ironbank/veeam/kasten/` to the new tag.
4. Update `upstream.global.image.tag` in `chart/values.yaml` to the same version.
   Check the Iron Bank tags for `prometheus`, `prometheus-config-reloader`, and `dex` too.
5. Confirm Iron Bank has every image at the new tag. The Kasten images live in the
   [`dsop/veeam/kasten`](https://repo1.dso.mil/dsop/veeam/kasten) group, and each project's `hardening_manifest.yaml` lists the tag.
   `k10tools ironbank image list` prints the full list for a release.
6. Run `helm dependency update ./chart` (needs a registry1 login for the `bb-common` and `gluon` OCI charts).
7. Render the upstream chart and compare it with the previous version:

   ```shell
   helm template k10 chart -n kasten-io --kube-version 1.35.0 > /tmp/new.yaml
   ```

   Check for:
   - New Deployments or init containers, and their `securityContext`.
     New capabilities or root users need a Kyverno exception in the umbrella (`chart/templates/kasten/_policyexceptions.tpl` in Big Bang).
   - New Services or ports. Metrics ports belong in `kasten.metricsPorts` (`chart/templates/bigbang/_helpers.tpl`) and in the `kasten:[...]` ingress rule in `chart/values.yaml`. Note that the upstream chart labels its pods `app.kubernetes.io/name: upstream` (the dependency alias), so select on that label or on `app.kubernetes.io/instance`.
   - Changes to the aggregated API port (`service.aggregatedApiPort`) or the APIService list.
   - Changes to the upstream dashboards in `charts/k10/grafana/dashboards`, especially their label selectors and the
     `action_ended_total` counter, which the `KastenActionFailed` alert uses.
   - Changed upstream defaults. `chart/values.yaml` only sets `upstream` values that differ from the upstream defaults,
     so compare the new upstream `values.yaml` with the list in [BBCHANGES.md](BBCHANGES.md).
8. Update `CHANGELOG.md` and regenerate `README.md` with helm-docs ([gluon instructions](https://repo1.dso.mil/big-bang/product/packages/gluon/-/blob/master/docs/bb-package-readme.md)).
9. Test with the Big Bang umbrella as described below, in both ambient and sidecar mode.

## Modifications made to the upstream chart

None. See [BBCHANGES.md](BBCHANGES.md) for the default values and templates Big Bang adds around it.

## Testing new Kasten versions

Use a k3d cluster with Big Bang. The [dev override](dev-overrides/kasten-testing.yaml) enables Kasten with the core packages and points it at a branch.

The test exports a restore point to Garage, an S3-compatible service that runs outside the cluster. Create the k3d
cluster with `k3d-dev.sh --external-dependencies` so Garage is available at `garage:3900` on the `k3d-dependencies`
network with the default test credentials. Big Bang's `manage.sh` pre-creates the `kasten` bucket.

```shell
helm upgrade -i bigbang ../bigbang/chart -n bigbang --create-namespace \
  -f ../bigbang/tests/test-values.yaml \
  -f docs/dev-overrides/kasten-testing.yaml \
  -f <registry-credentials>.yaml
```

Then check:

1. All Big Bang HelmReleases are `Ready`, including `kasten`.
2. Every pod in `kasten-io` is `Running`, with no Kyverno admission denials in `kubectl get events -n kasten-io`.
3. `kubectl get apiservice | grep kio.kasten.io` shows every APIService as `True`.
4. `https://kasten.dev.bigbang.mil/` redirects to `/k10/` and shows the login page.
   Sign in with the token of a service account that has Kasten RBAC. For a quick check, the `gateway` service account
   already has it: `kubectl -n kasten-io create token gateway --duration=1h`. For real use, bind a dedicated
   service account to `k10-admin` as described in the [Big Bang Kasten page](https://repo1.dso.mil/big-bang/bigbang/-/blob/master/docs/packages/addons/kasten.md).
5. In Prometheus, `up{namespace="kasten-io"}` is 1 for every Kasten service target.
6. Grafana has the "Kasten Health", "Kasten Catalog", and "Kasten REST API" dashboards, and they show data.
7. Loki has logs for `{namespace="kasten-io"}`.
8. `helm test k10 -n bigbang` passes. Flux keeps the Helm release record in the `bigbang` namespace, so
   `-n kasten-io` reports that the release does not exist. The test backs up, deletes, and restores the
   `kasten-bbtest` namespace, and also exports to S3 when `bbtests.scripts.envs.S3_ENDPOINT` is set (Big Bang's CI
   values and the dev override export to Garage). The export runs Kasten's `data-mover-svc` and `create-repo` worker
   pods, which need the `kasten-worker-pods` Kyverno exception from the umbrella. The test namespace has no volume.
   The test's cluster-wide RBAC is removed again when the test succeeds.
9. Run a manual backup, export, and restore of a stateful workload with a CSI StorageClass that supports snapshots,
   if your cluster has one. k3d's `local-path` provisioner does not support snapshots, so Kasten only protects specs
   and generic volume data there. This is the only check that exercises the pods that move volume data
   (`copy-vol-data` and `restore-data`) under Kyverno, NetworkPolicies, and Istio. They need a
   StorageSecurityContext for the volume; see [Exporting volume data](overview.md#exporting-volume-data).
10. In Prometheus, check that the `kasten` rule group is loaded. Cancel or fail an action and confirm `KastenActionFailed` fires.
