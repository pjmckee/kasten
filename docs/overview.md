# Veeam Kasten

## Overview

[Veeam Kasten](https://docs.kasten.io/latest/) (also called Kasten K10) backs up and restores Kubernetes applications.
It protects application resources and persistent volume data, exports restore points to object storage, and supports
disaster recovery and moving applications between clusters.

Kasten treats each namespace as an application. Policies choose applications, take snapshots, and optionally export
them to a location profile such as S3, Azure Blob, Google Cloud Storage, or NFS. Restores bring an application back
into the same or a different namespace or cluster.

## How it runs in Big Bang

- Release `k10` in namespace `kasten-io`, installed by Flux from the Big Bang umbrella (`packages.kasten`).
- Iron Bank images from `registry1.dso.mil/ironbank/veeam/kasten`.
- The dashboard is published at `https://kasten.<domain>/k10/` through the Istio ingress gateway.
  Sign-in uses a Kubernetes service account token by default, or OIDC through Keycloak when `packages.kasten.sso.enabled` is true.
- Kasten registers aggregated APIs (`apps`, `actions`, `repositories`, `vault`, and `dr` under `kio.kasten.io`)
  served by `aggregatedapis-svc`. Restore points and actions are read and created through these APIs.
- Kasten keeps its own Prometheus for its dashboard reports. Big Bang Prometheus also scrapes the Kasten services, and
  the Kasten Grafana dashboards are installed for Big Bang Grafana.

## CPU requirement

The Iron Bank Kasten 9.0.x images are built on UBI 10, which requires x86-64-v3 CPUs (AVX2, BMI1/2, FMA, F16C,
LZCNT, MOVBE). On older CPUs, or virtual machines whose CPU model hides any of these, every Kasten container exits
immediately with `Fatal glibc error: CPU does not support x86-64-v3`. Check a node with
`/lib64/ld-linux-x86-64.so.2 --help`; it must list `x86-64-v3 (supported, searched)`.

## Storage

Kasten needs:

- A default StorageClass for its own PVCs (catalog, jobs, logging, metering, and Prometheus; about 70 GiB in total by default).
  Change the sizes with `upstream.global.persistence.*`.
- A CSI driver with a `VolumeSnapshotClass` to snapshot application volumes. Without one, Kasten can still protect
  application specs, and can protect volume data only through its generic volume backup.
- A location profile (object storage or NFS) to keep backups outside the cluster. Location profiles are created in the
  dashboard or as `profiles.config.kio.kasten.io` resources; they are not Helm values.

## Exporting volume data

A policy with an export action copies the backup, including volume data, to a location profile. Kasten does this with
short-lived worker pods in `kasten-io`, and two things in a Big Bang cluster affect them:

- **Kyverno.** The worker pods add the `CHOWN`, `FOWNER`, and `DAC_OVERRIDE` capabilities. The Big Bang umbrella
  adds the `kasten-worker-pods` policy exception for them. The pods that read and write volume data (`copy-vol-data`
  and `restore-data`) also run as root by default, which Big Bang's non-root policies deny. Create a
  `StorageSecurityContext` with the user and group that own the application's files, and bind it to the StorageClass
  with a `StorageSecurityContextBinding`, both in `kasten-io`. Kasten then runs those pods as that user.
  The [Big Bang Kasten page](https://repo1.dso.mil/big-bang/bigbang/-/blob/master/docs/packages/addons/kasten.md#kyverno)
  has an example.
- **NetworkPolicies.** Egress to object storage is allowed on port 443 by default. For storage on another port or
  inside the cluster, such as Big Bang's MinIO on 9000, add an egress rule under
  `bb-common.networkPolicies.egress.from."*".to`.

## Licensing

Kasten is commercial software from Veeam. Without a license key it runs in its free edition: up to 5 worker nodes
(50 for the first 30 days). Supply a license with `upstream.license` or a license Secret. You must accept the
Kasten EULA, either in the dashboard on first sign-in or with `upstream.eula.accept`, `upstream.eula.company`, and
`upstream.eula.email`.
